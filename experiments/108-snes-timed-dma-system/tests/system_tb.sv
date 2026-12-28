module system_tb;
    logic clk=0;always #5 clk=!clk;
    logic system_reset=1,advance=1;
    wire boot_ready;
    wire reset=system_reset||!boot_ready;
    wire idle,done,fault,rejected,restore_accepted,step,restore_valid;
    wire [127:0] cpu_state,restore_cpu;
    wire [654:0] device_state,restore_devices;
    wire [11:0] pad1,pad2;
    wire frame_open,master_tick,backend_wait;
    wire [31:0] raster_field;
    wire [8:0] hcount,vcount;
    wire ram_valid,ram_write,rom_valid,vram_valid,cgram_valid,forced_blank;
    wire [16:0] ram_address;
    wire [7:0] ram_wdata,cgram_address,ram_rdata;
    wire [21:0] rom_address;
    wire [14:0] vram_word,cgram_wdata;
    wire [1:0] vram_lanes;
    wire [15:0] vram_wdata;
    wire [3:0] brightness;
    wire ram_ready,vram_ready,cgram_ready;
    logic [7:0] rom[0:32767];
    logic rom_ready=1;
    wire [7:0] rom_rdata=rom[rom_address[14:0]];
    wire [6:0] allocated_pages;
    wire [7:0] free_pages=8'd64-{1'b0,allocated_pages};
    snes_timed_dma_system dut(.*);
    wire guest_valid,guest_write,guest_conflict,guest_ready,owner_fault;
    wire [15:0] guest_address;
    wire [3:0] guest_mask;
    wire [31:0] guest_data,guest_rdata;
    snes_memory_map mapper(ram_valid,ram_write,ram_address,ram_wdata,vram_valid,vram_word,vram_lanes,vram_wdata,
        cgram_valid,cgram_address,cgram_wdata,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,ram_ready,vram_ready,cgram_ready,ram_rdata);
    wire host_valid,host_ready,host_done,host_rejected;
    wire [2:0] host_op;
    logic peek_valid=0;
    logic [15:0] host_address=0;
    wire [31:0] host_target,host_data,frame,retained_floor;
    snes_memory_owner #(.POOL_BITS(6)) owner(clk,system_reset,boot_ready,guest_valid,guest_write,guest_conflict,
        guest_address,guest_mask,guest_data,guest_ready,guest_rdata,owner_fault,host_valid,host_op,
        host_target,host_address,host_ready,host_done,host_rejected,host_data,frame_open,frame,retained_floor,allocated_pages);
    logic cmd_valid=0;
    logic [1:0] cmd_op=0;
    logic [6:0] cmd_steps=0;
    logic [31:0] cmd_target=0;
    logic [23:0] cmd_context=0;
    wire cmd_ready,cmd_done,cmd_rejected,controller_fault,publish;
    wire [31:0] published_frame;
    wire [127:0] published_cpu;
    wire [654:0] published_devices;
    wire [23:0] context_state;
    wire ctl_mem_valid;
    wire [2:0] ctl_mem_op;
    wire [31:0] ctl_mem_target;
    assign {pad1,pad2}=context_state;
    assign host_valid=peek_valid||ctl_mem_valid;
    assign host_op=peek_valid?3'd6:ctl_mem_op;
    assign host_target=ctl_mem_target;
    snes_timed_slice_controller ctl(clk,reset,cmd_valid,cmd_op,cmd_steps,cmd_target,cmd_context,
        cmd_ready,cmd_done,cmd_rejected,controller_fault,publish,published_frame,published_cpu,published_devices,
        step,restore_valid,restore_cpu,restore_devices,idle,done,fault,rejected,restore_accepted,cpu_state,device_state,
        context_state,ctl_mem_valid,ctl_mem_op,ctl_mem_target,host_ready,host_done,host_rejected,owner_fault,
        frame,retained_floor,allocated_pages);
    integer i,idx=0,cycle=0,ticks=0,cpu_ticks=0,dma_ticks=0,wait_ticks=0,steps=0,dma_writes=0,publications=0,checks=0,waits;
    integer wait_mode=0,peak_pages=0,pressure_start_steps;
    always @(posedge clk)if(reset)peak_pages<=0;else if(allocated_pages>peak_pages)peak_pages<=allocated_pages;
    always @(posedge clk)if(!reset)begin
        cycle<=cycle+1;
        if(controller_fault||owner_fault||fault||rejected||guest_conflict)$fatal(1,"system fault");
        if(master_tick)ticks<=ticks+1;
        if(dut.pacer_tick)cpu_ticks<=cpu_ticks+1;
        if(dut.dma_tick)dma_ticks<=dma_ticks+1;
        if(backend_wait)wait_ticks<=wait_ticks+1;
        if(dut.pacer_tick&&dut.dma_tick||backend_wait&&master_tick)$fatal(1,"nonexclusive time");
        if(dut.dma_owner&&(step||dut.cpu_valid||!dut.cpu_idle))$fatal(1,"nonexclusive bus");
        if(dut.dma_owner&&dut.dma_valid&&dut.dma_write&&dut.shared_ready)dma_writes<=dma_writes+1;
        if(done)steps<=steps+1;
        if(publish)publications<=publications+1;
    end
    always @(negedge clk)if(!reset)begin
        rom_ready=wait_mode==0?(cycle%3)!=1:(cycle%11)==0;
        advance=wait_mode==0?1:(cycle%4)!=1;
    end
    task tick;begin @(posedge clk);#1;end endtask
    task emit(input [7:0] d);begin rom[idx]=d;idx=idx+1;end endtask
    task put(input [15:0] a,input [7:0] d);begin emit('ha9);emit(d);emit('h8d);emit(a[7:0]);emit(a[15:8]);end endtask
    task configure(input integer ch,input [7:0] mode,input [7:0] b,input [15:0] a,input [7:0] count);
      begin put(16'h4300+ch*16,mode);put(16'h4301+ch*16,b);put(16'h4302+ch*16,a[7:0]);put(16'h4303+ch*16,a[15:8]);
        put(16'h4304+ch*16,0);put(16'h4305+ch*16,count);put(16'h4306+ch*16,0);end
    endtask
    task command(input [1:0] op,input [6:0] budget,input [31:0] target,input [11:0] pad);
        logic [31:0] previous;
        begin @(negedge clk);if(!cmd_ready)$fatal(1,"command not ready");
            previous=published_frame;cmd_valid=1;cmd_op=op;cmd_steps=budget;cmd_target=target;cmd_context={pad,12'b0};
            tick();@(negedge clk);cmd_valid=0;waits=0;
            while(!cmd_done)begin
                if(published_frame!==previous)$fatal(1,"partial publication");
                tick();waits=waits+1;if(waits>200000)$fatal(1,"command timeout");
            end
            if(cmd_rejected||!idle)$fatal(1,"command rejected/not idle");
        end
    endtask
    task peek(input [15:0] addr,input [31:0] expected);
      begin @(negedge clk);if(!host_ready||!cmd_ready)$fatal(1,"peek not idle");
        peek_valid=1;host_address=addr;tick();@(negedge clk);peek_valid=0;waits=0;
        while(!host_done)begin tick();waits=waits+1;if(waits>1000)$fatal(1,"peek timeout");end
        if(host_rejected||host_data!==expected)$fatal(1,"word %h got %h expected %h",addr,host_data,expected);
        checks=checks+1;
      end
    endtask
    logic [31:0] expected[0:49279],baseline[0:49279];
    logic [15:0] tile[0:7];
    logic [14:0] color[0:3];
    logic [127:0] first_cpu;
    logic [654:0] first_devices;
    integer initial_ticks,initial_dma_ticks,initial_cpu_ticks,initial_wait,first_ticks,first_wait,second_ticks,second_wait;
    initial begin
        for(i=0;i<32768;i=i+1)rom[i]='hea;
        for(i=0;i<49280;i=i+1)begin baseline[i]=32'(i)*32'h9e3779b9;expected[i]=baseline[i];end
        // FastROM write, then original ROM/PPU/DMA program.
        put('h420d,1);put('h2100,'h80);put('h2115,'h80);put('h2116,0);put('h2117,0);put('h2121,0);
        configure(0,1,'h18,'h9000,16);configure(1,0,'h22,'h9020,8);
        put('h420b,3);put('h2100,'h0f);
        put('h4016,1);put('h4016,0);emit('had);emit('h16);emit('h40);emit('h29);emit(1);emit('h8d);emit('h10);emit(0);emit('hdb);
        rom['h7ffc]=0;rom['h7ffd]='h80;
        for(i=0;i<8;i=i+1)begin tile[i]=16'h935a^(16'h0137*i);rom['h1000+i*2]=tile[i][7:0];rom['h1001+i*2]=tile[i][15:8];
            if(i%2==0)expected['h8000+i/2][15:0]=tile[i];else expected['h8000+i/2][31:16]=tile[i];end
        color[0]=0;color[1]='h001f;color[2]='h03e0;color[3]='h7c00;
        for(i=0;i<4;i=i+1)begin rom['h1020+i*2]=color[i][7:0];rom['h1021+i*2]={1'b1,color[i][14:8]};
            if(i%2==0)expected['hc000+i/2][15:0]={1'b0,color[i]};else expected['hc000+i/2][31:16]={1'b0,color[i]};end
        repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
        command(0,20,0,0);if(published_frame!==1||allocated_pages!==0)$fatal(1,"first slice");
        initial_ticks=ticks;initial_dma_ticks=dma_ticks;initial_cpu_ticks=cpu_ticks;initial_wait=wait_ticks;
        command(0,40,0,'h800);
        if(dma_ticks-initial_dma_ticks!==216||dma_writes!==24||allocated_pages!==3||forced_blank)$fatal(1,"timed DMA slice");
        first_ticks=ticks-initial_ticks;first_wait=wait_ticks-initial_wait;first_cpu=published_cpu;first_devices=published_devices;
        expected[4][7:0]=1;
        for(i=0;i<49280;i=i+1)peek(i[15:0],expected[i]);
        command(1,0,1,0);for(i=0;i<49280;i=i+1)peek(i[15:0],baseline[i]);
        initial_ticks=ticks;initial_wait=wait_ticks;wait_mode=1;
        command(0,40,0,0);second_ticks=ticks-initial_ticks;second_wait=wait_ticks-initial_wait;
        if(first_ticks!==second_ticks||published_devices[654:602]!==first_devices[654:602]||dma_writes!==48)$fatal(1,"corrected timing");
        expected[4][7:0]=0;for(i=0;i<49280;i=i+1)peek(i[15:0],expected[i]);
        command(1,0,1,0);initial_ticks=ticks;
        command(0,40,0,'h800);
        if(ticks-initial_ticks!==first_ticks||published_cpu!==first_cpu||published_devices!==first_devices||dma_writes!==72)
            $fatal(1,"exact paced DMA replay");
        expected[4][7:0]=1;for(i=0;i<49280;i=i+1)peek(i[15:0],expected[i]);
        if(ticks!==cpu_ticks+dma_ticks||dma_ticks!==648)$fatal(1,"master tick ownership");
        command(2,0,2,0);
        if(retained_floor!==2||allocated_pages!==0)$fatal(1,"confirmation");
        tick();
        $display("timed slices CPU steps=%0d DMA bytes=%0d CPU virtual ticks=%0d DMA virtual ticks=%0d repeated slice ticks=%0d wait=%0d/%0d checks=%0d publications=%0d",steps,dma_writes,cpu_ticks,dma_ticks,first_ticks,first_wait,second_wait,checks,publications);
        // Actual CPU stress: 29 distinct WRAM pages consume the 64-page
        // pool below 36 reserved slots. Abort before another instruction.
        @(negedge clk);system_reset=1;wait_mode=0;idx=0;
        for(i=0;i<32768;i=i+1)rom[i]='hea;
        for(i=0;i<30;i=i+1)put(16'h1000+i*128,8'h77);
        emit('hdb);rom['h7ffc]=0;rom['h7ffd]='h80;
        repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
        first_cpu=published_cpu;first_devices=published_devices;pressure_start_steps=steps;
        @(negedge clk);cmd_valid=1;cmd_op=0;cmd_steps=64;cmd_context=0;tick();@(negedge clk);cmd_valid=0;
        waits=0;
        while(!cmd_done)begin
            if(published_frame!==0||published_cpu!==first_cpu||published_devices!==first_devices)$fatal(1,"abort leaked publication");
            tick();waits=waits+1;if(waits>200000)$fatal(1,"capacity abort timeout");
        end
        if(!cmd_rejected||allocated_pages!==0||frame!==0||cpu_state!==first_cpu||device_state!==first_devices||peak_pages!=29||steps-pressure_start_steps!=58)$fatal(1,"36-page admission abort");
        for(i=0;i<49280;i=i+1)peek(i[15:0],baseline[i]);
        $display("36-page CPU+DMA reserve: real 29-page pressure aborted, complete 49280-word image and time state restored; total checks=%0d",checks);
        $finish;
    end
endmodule
