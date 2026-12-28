module paced_cpu_tb;
    logic clk=0;always #5 clk=!clk;
    logic reset=1,step=0,advance=1,restore=0;
    wire idle,done,fault,cpu_valid,cpu_write,cpu_ready,cpu_rejected;
    wire [23:0] cpu_address;
    wire [7:0] cpu_wdata,cpu_rdata;
    wire [127:0] cpu_cp;
    wire cpu_restored;
    wire [1:0] irq_ack;
    logic [127:0] initial_cpu,final_cpu;
    wire bus_valid,bus_write,bus_ready,bus_rejected;
    wire [23:0] bus_address;
    wire [7:0] bus_wdata,bus_rdata;
    wire master_tick,backend_wait,pacer_idle,fastrom,pacer_restored;
    logic initial_fast;
    snes_bus_pacer pacer(clk,reset,advance,cpu_valid,cpu_write,cpu_address,cpu_wdata,
        cpu_ready,cpu_rejected,cpu_rdata,bus_valid,bus_write,bus_address,bus_wdata,bus_ready,bus_rejected,
        bus_rdata,master_tick,backend_wait,pacer_idle,fastrom,restore,initial_fast,pacer_restored);
    wire [8:0] hcount,vcount;
    wire [2:0] subdot;
    wire [31:0] frame_number;
    wire hblank,vblank,dot_tick,time_restored;
    wire [52:0] time_cp;
    logic [52:0] initial_time,final_time;
    snes_ntsc_time clockgen(clk,reset,master_tick,hcount,vcount,subdot,frame_number,hblank,vblank,dot_tick,
        restore,initial_time,time_restored,time_cp);
    wire nmi,irq,io_selected,io_ready,io_rejected,io_restored;
    wire [63:0] io_cp;
    logic [63:0] initial_io,final_io;
    logic [7:0] mdr=0,initial_mdr,final_mdr;
    wire [7:0] io_rdata,mem_rdata;
    wire mem_ready,mem_rejected,mem_restored;
    wire [24:0] mem_cp;
    logic [24:0] initial_mem,final_mem;
    wire ram_valid,ram_write,rom_valid;
    wire [16:0] ram_address;
    wire [21:0] rom_address;
    wire [7:0] ram_wdata;
    logic ram_ready=1,rom_ready=1;
    logic [7:0] ram[0:131071],rom[0:32767];
    cpu816_interrupt cpu(clk,reset,step,idle,done,fault,cpu_valid,cpu_write,cpu_address,cpu_wdata,cpu_ready,
        cpu_rdata,restore,initial_cpu,cpu_restored,cpu_cp,irq,nmi,irq_ack);
    snes_cpu_io io(clk,reset,bus_valid,bus_write,bus_address,bus_wdata,mdr,io_selected,io_ready,io_rejected,
        io_rdata,vblank,hblank,dot_tick,hcount,vcount,12'h800,12'b0,irq_ack==2'b10,nmi,irq,
        restore,initial_io,io_restored,io_cp);
    snes_bus mem(clk,reset,bus_valid&&!io_selected,bus_write,bus_address,bus_wdata,mem_ready,mem_rejected,mem_rdata,
        ram_valid,ram_write,ram_address,ram_wdata,ram_ready,ram[ram_address],
        rom_valid,rom_address,rom_ready,rom[rom_address[14:0]],restore,initial_mem,mem_restored,mem_cp);
    assign bus_ready=io_selected?io_ready:mem_ready;
    assign bus_rejected=io_selected?io_rejected:mem_rejected;
    assign bus_rdata=io_selected?io_rdata:mem_rdata;
    integer i,idx,cycle=0,ticks=0,expected_ticks=0,accepts=0,fast=0,slow=0,xslow=0,wait_clocks=0,steps=0,timeout;
    integer mode=0,initial_ticks,initial_accepts,initial_fast_count,initial_slow_count,initial_xslow_count;
    integer first_ticks,first_accepts,first_wait,first_fast,first_slow,first_xslow;
    integer length,b,o;
    logic oracle_fast=0;
    always @(posedge clk)begin
        if(reset)mdr<=0;
        else begin
            cycle<=cycle+1;
            if(master_tick)ticks<=ticks+1;
            if(backend_wait)wait_clocks<=wait_clocks+1;
            if(master_tick&&backend_wait)$fatal(1,"virtual time during backend wait");
            if(ram_valid&&ram_ready&&ram_write)ram[ram_address]<=ram_wdata;
            if(cpu_rejected||fault)$fatal(1,"unexpected CPU rejection");
            if(restore)begin mdr<=initial_mdr;oracle_fast<=initial_fast;end
            else if(cpu_valid&&cpu_ready)begin
                mdr<=cpu_write?cpu_wdata:cpu_rdata;
                b=cpu_address[23:16];o=cpu_address[15:0];length=8;
                if(b<64||(b>=128&&b<192))begin
                    if(o>=8192&&o<24576)length=(o>=16384&&o<16896)?12:6;
                    else if(b>=128&&o>=32768&&oracle_fast)length=6;
                end else if(b>=192&&oracle_fast)length=6;
                expected_ticks<=expected_ticks+length;accepts<=accepts+1;
                case(length)6:fast<=fast+1;8:slow<=slow+1;12:xslow<=xslow+1;endcase
                if(cpu_write&&!(b&64)&&o==16'h420d)oracle_fast<=cpu_wdata[0];
                if(fastrom!==oracle_fast)$fatal(1,"fastrom state ahead of accepted write");
            end
        end
    end
    task tick;begin @(posedge clk);#1;end endtask
    task emit(input [7:0] d);begin rom[idx]=d;idx=idx+1;end endtask
    task put(input [15:0] a,input [7:0] d);begin emit('ha9);emit(d);emit('h8d);emit(a[7:0]);emit(a[15:8]);end endtask
    task run;
      begin
        while(!cpu_cp[122])begin
            @(negedge clk);step=1;tick();@(negedge clk);step=0;timeout=0;
            while(!done)begin
                ram_ready=mode==0?(cycle%3!=0):(cycle%11==0);
                rom_ready=mode==0?(cycle%4!=1):(cycle%13==0);
                advance=(cycle%3!=1); // independent fabric CE pauses
                tick();@(negedge clk);timeout=timeout+1;
                if(timeout>1000)$fatal(1,"instruction timeout");
            end
            steps=steps+1;if(steps>100)$fatal(1,"STP missing");
        end
        ram_ready=1;rom_ready=1;
      end
    endtask
    initial begin
        for(i=0;i<131072;i=i+1)ram[i]=0;
        for(i=0;i<32768;i=i+1)rom[i]='hea;
        idx=0;emit('h5c);emit('h10);emit('h80);emit('h80);
        idx=16;put('h420d,1);put('h1234,'ha5);
        emit('haf);emit('h34);emit('h12);emit('h7e);emit('h8d);emit('h35);emit('h12);
        put('h4016,1);put('h4016,0);
        emit('had);emit('h16);emit('h40);emit('h8d);emit('h36);emit('h12);
        put('h420d,0);emit('hdb);
        rom['h7ffc]=0;rom['h7ffd]='h80;
        repeat(2)tick();@(negedge clk);reset=0;while(!idle)tick();
        initial_cpu=cpu_cp;initial_io=io_cp;initial_mem=mem_cp;initial_time=time_cp;
        initial_fast=fastrom;initial_mdr=mdr;initial_ticks=ticks;initial_accepts=accepts;
        initial_fast_count=fast;initial_slow_count=slow;initial_xslow_count=xslow;
        run();
        if(ticks!==expected_ticks||ram['h1234]!==8'ha5||ram['h1235]!==8'ha5||ram['h1236]!==8'h41||fastrom)$fatal(1,"first execution");
        final_cpu=cpu_cp;final_io=io_cp;final_mem=mem_cp;final_time=time_cp;final_mdr=mdr;
        first_ticks=ticks-initial_ticks;first_accepts=accepts-initial_accepts;first_wait=wait_clocks;
        first_fast=fast-initial_fast_count;first_slow=slow-initial_slow_count;first_xslow=xslow-initial_xslow_count;
        @(negedge clk);restore=1;advance=0;ram['h1234]=0;ram['h1235]=0;ram['h1236]=0;#1;
        if(!pacer_restored||!time_restored||!mem_restored||!io_restored)$fatal(1,"restore refused");
        tick();if(!cpu_restored||time_cp!==initial_time||cpu_cp!==initial_cpu)$fatal(1,"restore failed");
        @(negedge clk);restore=0;mode=1;advance=1;
        run();
        if(cpu_cp!==final_cpu||io_cp!==final_io||mem_cp!==final_mem||time_cp!==final_time||mdr!==final_mdr||
            ticks-initial_ticks!==2*first_ticks||accepts-initial_accepts!==2*first_accepts||ticks!==expected_ticks||
            fast-initial_fast_count!==2*first_fast||slow-initial_slow_count!==2*first_slow||xslow-initial_xslow_count!==2*first_xslow||
            ram['h1234]!==8'ha5||ram['h1235]!==8'ha5||ram['h1236]!==8'h41||fastrom)$fatal(1,"paced replay mismatch");
        $display("paced CPU steps=%0d per-run byte accepts=%0d clocks=%0d fast/slow/xslow=%0d/%0d/%0d waits first=%0d second=%0d",
            steps,first_accepts,first_ticks,first_fast,first_slow,first_xslow,first_wait,wait_clocks-first_wait);
        $finish;
    end
endmodule
