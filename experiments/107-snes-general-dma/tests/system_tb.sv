module system_tb;
    logic clk=0;always #5 clk=!clk;
    logic system_reset=1,step=0,restore=0;
    wire boot_ready;wire reset=system_reset||!boot_ready;
    wire cpu_idle,cpu_done,cpu_fault,cpu_valid,cpu_write,cpu_ready,cpu_restored;
    wire [23:0] cpu_address;
    wire [7:0] cpu_wdata,cpu_rdata;
    wire [127:0] cpu_cp;
    logic [127:0] initial_cpu,final_cpu;
    wire [1:0] irq_ack;
    wire dma_selected,dma_ready,dma_rejected,dma_block,dma_owner,dma_done,dma_fault,dma_tick,dma_valid,dma_write,dma_restored;
    wire [23:0] dma_address;
    wire [7:0] dma_wdata,dma_rdata;
    wire [455:0] dma_cp;
    logic [455:0] initial_dma,final_dma;
    wire frame_open;
    wire [5:0] allocated_pages;
    wire [7:0] free_pages=8'd32-{2'b0,allocated_pages};
    wire shared_valid=dma_owner?dma_valid:cpu_valid&&!dma_selected;
    wire shared_write=dma_owner?dma_write:cpu_write;
    wire [23:0] shared_address=dma_owner?dma_address:cpu_address;
    wire [7:0] shared_wdata=dma_owner?dma_wdata:cpu_wdata;
    wire shared_ready,shared_rejected;
    wire [7:0] shared_rdata;
    logic [7:0] mdr=0,initial_mdr,final_mdr;
    assign cpu_ready=!dma_owner&&(dma_selected?dma_ready:shared_ready);
    assign cpu_rdata=dma_selected?dma_rdata:shared_rdata;
    snes_dma dma(clk,reset,cpu_valid&&!dma_owner,cpu_write,cpu_address,cpu_wdata,dma_selected,dma_ready,dma_rejected,dma_rdata,
        frame_open,free_pages,cpu_idle,dma_block,dma_owner,dma_done,dma_fault,dma_tick,dma_valid,dma_write,dma_address,
        dma_wdata,shared_ready,shared_rejected,shared_rdata,restore,initial_dma,dma_restored,dma_cp);
    wire io_selected,io_ready,io_rejected,nmi,irq,io_restored;
    wire [7:0] io_rdata;
    wire [63:0] io_cp;
    logic [63:0] initial_io,final_io;
    snes_cpu_io io(clk,reset,shared_valid,shared_write,shared_address,shared_wdata,mdr,io_selected,io_ready,io_rejected,io_rdata,
        1'b0,1'b0,1'b0,9'b0,9'b0,12'b0,12'b0,irq_ack==2'b10,nmi,irq,restore,initial_io,io_restored,io_cp);
    cpu816_interrupt cpu(clk,reset,step&&!dma_block,cpu_idle,cpu_done,cpu_fault,cpu_valid,cpu_write,cpu_address,cpu_wdata,
        cpu_ready,cpu_rdata,restore,initial_cpu,cpu_restored,cpu_cp,irq,nmi,irq_ack);
    wire ppu_selected,ppu_ready,ppu_rejected,vram_valid,cgram_valid,forced_blank,ppu_restored;
    wire [14:0] vram_word,cgram_wdata;
    wire [1:0] vram_lanes;
    wire [15:0] vram_wdata;
    wire [7:0] cgram_address;
    wire [3:0] brightness;
    wire [47:0] ppu_cp;
    logic [47:0] initial_ppu,final_ppu;
    wire vram_ready,cgram_ready;
    snes_ppu_ports ppu(clk,reset,shared_valid,shared_write,shared_address,shared_wdata,1'b0,
        ppu_selected,ppu_ready,ppu_rejected,vram_valid,vram_word,vram_lanes,vram_wdata,vram_ready,
        cgram_valid,cgram_address,cgram_wdata,cgram_ready,forced_blank,brightness,restore,initial_ppu,ppu_restored,ppu_cp);
    wire mem_ready,mem_rejected,mem_restored,ram_valid,ram_write,rom_valid,ram_ready;
    wire [24:0] mem_cp;
    logic [24:0] initial_mem,final_mem;
    wire [7:0] mem_rdata,ram_wdata,ram_rdata;
    wire [16:0] ram_address;
    wire [21:0] rom_address;
    logic [7:0] rom[0:32767];
    logic rom_ready=1;
    snes_bus mem(clk,reset,shared_valid&&!io_selected&&!ppu_selected,shared_write,shared_address,shared_wdata,
        mem_ready,mem_rejected,mem_rdata,ram_valid,ram_write,ram_address,ram_wdata,ram_ready,ram_rdata,
        rom_valid,rom_address,rom_ready,rom[rom_address[14:0]],restore,initial_mem,mem_restored,mem_cp);
    assign shared_ready=io_selected?io_ready:ppu_selected?ppu_ready:mem_ready;
    assign shared_rejected=io_selected?io_rejected:ppu_selected?ppu_rejected:mem_rejected;
    assign shared_rdata=io_selected?io_rdata:mem_rdata;
    wire guest_valid,guest_write,guest_conflict,guest_ready,owner_fault;
    wire [15:0] guest_address;
    wire [3:0] guest_mask;
    wire [31:0] guest_data,guest_rdata;
    snes_memory_map mapper(ram_valid,ram_write,ram_address,ram_wdata,vram_valid,vram_word,vram_lanes,vram_wdata,
        cgram_valid,cgram_address,cgram_wdata,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,ram_ready,vram_ready,cgram_ready,ram_rdata);
    logic host_valid=0;
    logic [2:0] host_op=0;
    logic [31:0] host_target=0;
    logic [15:0] host_address=0;
    wire host_ready,host_done,host_rejected;
    wire [31:0] host_data,frame,retained_floor;
    snes_memory_owner owner(clk,system_reset,boot_ready,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,owner_fault,host_valid,host_op,host_target,host_address,
        host_ready,host_done,host_rejected,host_data,frame_open,frame,retained_floor,allocated_pages);
    integer cycle=0,steps=0,ticks=0,dma_writes=0,dma_reads=0,transfers=0,checks=0,i,idx=0,waits;
    always @(posedge clk)if(!reset)begin
        cycle<=cycle+1;
        if(cpu_fault||dma_fault||owner_fault||guest_conflict||shared_rejected||dma_rejected)$fatal(1,"system failure");
        if(dma_owner&&(!cpu_idle||cpu_valid||step))$fatal(1,"CPU/DMA ownership overlap");
        if(dma_tick)ticks<=ticks+1;
        if(dma_done)transfers<=transfers+1;
        if(dma_owner&&dma_valid&&shared_ready)begin
            if(dma_write)dma_writes<=dma_writes+1;else dma_reads<=dma_reads+1;
        end
        if(restore)mdr<=initial_mdr;
        else if(cpu_valid&&cpu_ready)mdr<=cpu_write?cpu_wdata:cpu_rdata;
        else if(dma_owner&&dma_valid&&shared_ready)mdr<=dma_write?dma_wdata:shared_rdata;
    end
    task tick;begin @(posedge clk);#1;end endtask
    task emit(input [7:0] d);begin rom[idx]=d;idx=idx+1;end endtask
    task put(input [15:0] addr,input [7:0] d);begin emit('ha9);emit(d);emit('h8d);emit(addr[7:0]);emit(addr[15:8]);end endtask
    task configure(input integer ch,input [7:0] mode,input [7:0] b,input [15:0] a,input [7:0] count);
      begin put(16'h4300+ch*16,mode);put(16'h4301+ch*16,b);put(16'h4302+ch*16,a[7:0]);put(16'h4303+ch*16,a[15:8]);
        put(16'h4304+ch*16,0);put(16'h4305+ch*16,count);put(16'h4306+ch*16,0);end
    endtask
    task admin(input [2:0] op,input [31:0] target,input [15:0] addr);
      begin @(negedge clk);if(!host_ready||dma_block)$fatal(1,"host not idle");
        host_valid=1;host_op=op;host_target=target;host_address=addr;tick();@(negedge clk);host_valid=0;waits=0;
        while(!host_done)begin tick();waits=waits+1;if(waits>100000)$fatal(1,"admin timeout");end
        if(host_rejected)$fatal(1,"admin rejected");
      end
    endtask
    task run;
      begin
        while(!cpu_cp[122])begin
            @(negedge clk);
            while(dma_block)begin tick();@(negedge clk);rom_ready=(cycle%7)==0;end
            rom_ready=1;step=1;tick();@(negedge clk);step=0;waits=0;
            while(!cpu_done)begin tick();waits=waits+1;if(waits>5000)$fatal(1,"CPU timeout");end
            steps=steps+1;if(steps>150)$fatal(1,"STP missing");
        end
      end
    endtask
    logic [31:0] expected[0:49279],initial_words[0:49279];
    logic [15:0] tile[0:7];
    logic [14:0] color[0:3];
    initial begin
        for(i=0;i<32768;i=i+1)rom[i]='hea;
        for(i=0;i<49280;i=i+1)begin initial_words[i]=32'(i)*32'h9e3779b9;expected[i]=initial_words[i];end
        put('h2100,'h80);put('h2115,'h80);put('h2116,0);put('h2117,0);put('h2121,0);
        configure(0,1,'h18,'h9000,16);configure(1,0,'h22,'h9020,8);
        put('h420b,3);put('h2100,'h0f);emit('hdb);
        rom['h7ffc]=0;rom['h7ffd]='h80;
        for(i=0;i<8;i=i+1)begin tile[i]=16'h935a^(16'h0137*i);rom['h1000+i*2]=tile[i][7:0];rom['h1001+i*2]=tile[i][15:8];
            if(i%2==0)expected['h8000+i/2][15:0]=tile[i];else expected['h8000+i/2][31:16]=tile[i];end
        color[0]=0;color[1]='h001f;color[2]='h03e0;color[3]='h7c00;
        for(i=0;i<4;i=i+1)begin rom['h1020+i*2]=color[i][7:0];rom['h1021+i*2]={1'b1,color[i][14:8]};
            if(i%2==0)expected['hc000+i/2][15:0]={1'b0,color[i]};else expected['hc000+i/2][31:16]={1'b0,color[i]};end
        repeat(3)tick();@(negedge clk);system_reset=0;while(!boot_ready)tick();while(!cpu_idle)tick();
        initial_cpu=cpu_cp;initial_mem=mem_cp;initial_io=io_cp;initial_ppu=ppu_cp;initial_dma=dma_cp;initial_mdr=mdr;
        admin(0,0,0);run();admin(2,0,0);
        if(ticks!==216||dma_reads!==24||dma_writes!==24||allocated_pages!==2||forced_blank)$fatal(1,"DMA completion");
        final_cpu=cpu_cp;final_mem=mem_cp;final_io=io_cp;final_ppu=ppu_cp;final_dma=dma_cp;final_mdr=mdr;
        for(i=0;i<49280;i=i+1)begin admin(6,0,i[15:0]);if(host_data!==expected[i])$fatal(1,"first memory %h",i);checks=checks+1;end
        admin(3,0,0);
        for(i=0;i<49280;i=i+1)begin admin(6,0,i[15:0]);if(host_data!==initial_words[i])$fatal(1,"rewind memory %h",i);checks=checks+1;end
        @(negedge clk);restore=1;#1;
        if(!dma_restored||!mem_restored||!io_restored||!ppu_restored)$fatal(1,"restore refusal");
        tick();if(!cpu_restored||dma_cp!==initial_dma)$fatal(1,"DMA restore");
        @(negedge clk);restore=0;
        admin(0,0,0);run();admin(2,0,0);
        if(cpu_cp!==final_cpu||mem_cp!==final_mem||io_cp!==final_io||ppu_cp!==final_ppu||dma_cp!==final_dma||mdr!==final_mdr||
           ticks!==432||dma_reads!==48||dma_writes!==48||allocated_pages!==2||transfers!==2)$fatal(1,"DMA replay");
        for(i=0;i<49280;i=i+1)begin admin(6,0,i[15:0]);if(host_data!==expected[i])$fatal(1,"replay memory %h",i);checks=checks+1;end
        $display("CPU steps=%0d DMA reads=%0d writes=%0d virtual DMA ticks=%0d allocations=%0d canonical checks=%0d",steps,dma_reads,dma_writes,ticks,allocated_pages,checks);
        $finish;
    end
endmodule
