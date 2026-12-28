module system_tb;
    logic clk=0;always #5 clk=!clk;
    logic system_reset=1;wire step,restore_valid,vblank,hblank,dot_tick;
    wire [8:0] hcount,vcount;
    wire [11:0] pad1,pad2;
    wire idle,done,fault,rejected,restore_accepted,boot_ready;
    wire reset=system_reset||!boot_ready;
    wire [127:0] cpu_state;
    wire [144:0] device_state;
    wire [127:0] restore_cpu;
    wire [144:0] restore_devices;
    wire [1:0] interrupt_accepted;
    wire ram_valid,ram_write,rom_valid,vram_valid,cgram_valid,forced_blank;
    wire [16:0] ram_address;
    wire [7:0] ram_wdata,cgram_address,ram_rdata;
    wire [21:0] rom_address;
    wire [14:0] vram_word,cgram_wdata;
    wire [1:0] vram_lanes;
    wire [15:0] vram_wdata;
    wire [3:0] brightness;
    wire ram_ready,vram_ready,cgram_ready;
    logic rom_ready=1;
    logic [7:0] rom[0:32767];
    wire [7:0] rom_rdata=rom[rom_address[14:0]];
    snes_ppu_system dut(.*);
    wire guest_valid,guest_write,guest_conflict,guest_ready,owner_fault;
    wire [15:0] guest_address;
    wire [3:0] guest_mask;
    wire [31:0] guest_data,guest_rdata;
    snes_memory_map mapper(ram_valid,ram_write,ram_address,ram_wdata,vram_valid,vram_word,vram_lanes,vram_wdata,
        cgram_valid,cgram_address,cgram_wdata,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,ram_ready,vram_ready,cgram_ready,ram_rdata);
    wire host_valid;logic peek_valid=0;
    wire [2:0] host_op;
    wire [31:0] host_target;
    logic [15:0] host_address=0;
    wire host_ready,host_done,host_rejected,frame_open;
    wire [31:0] host_data,frame,retained_floor;
    wire [3:0] allocated_pages;
    snes_memory_owner #(.POOL_BITS(3)) owner(clk,system_reset,boot_ready,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,owner_fault,host_valid,host_op,host_target,
        host_address,host_ready,host_done,host_rejected,host_data,frame_open,frame,retained_floor,allocated_pages);
    logic cmd_valid=0,cmd_dot=0;
    logic [1:0] cmd_op=0;
    logic [6:0] cmd_steps=0;
    logic [31:0] cmd_target=0;
    logic [43:0] cmd_context=0;
    wire cmd_ready,cmd_done,cmd_rejected,controller_fault,publish;
    wire [31:0] published_frame;
    wire [127:0] published_cpu;
    wire [144:0] published_devices;
    wire [43:0] context_state;
    wire ctl_mem_valid;
    wire [2:0] ctl_mem_op;
    wire [31:0] ctl_mem_target;
    assign {pad1,pad2,hcount,vcount,hblank,vblank}=context_state;
    assign host_valid=peek_valid||ctl_mem_valid;
    assign host_op=peek_valid?3'd6:ctl_mem_op;
    assign host_target=ctl_mem_target;
    snes_slice_controller #(.POOL_BITS(3)) ctl(clk,reset,cmd_valid,cmd_op,cmd_steps,cmd_target,cmd_context,cmd_dot,
        cmd_ready,cmd_done,cmd_rejected,controller_fault,publish,published_frame,published_cpu,published_devices,
        step,restore_valid,restore_cpu,restore_devices,idle,done,fault,rejected,restore_accepted,cpu_state,device_state,
        context_state,dot_tick,ctl_mem_valid,ctl_mem_op,ctl_mem_target,host_ready,host_done,host_rejected,owner_fault,
        frame,retained_floor,allocated_pages);
    integer i,idx=0,waits,commands=0,publications=0,checks=0,retirements=0,dot_events=0;
    always @(posedge clk)if(!reset)begin
        if(controller_fault||owner_fault||fault||rejected||guest_conflict)$fatal(1,"unexpected fault");
        if(done)retirements<=retirements+1;
        if(publish)publications<=publications+1;
        if(dot_tick)dot_events<=dot_events+1;
        if(dot_tick&&step)$fatal(1,"event and CPU step overlapped");
    end
    task tick;begin @(posedge clk);#1;end endtask
    task emit(input [7:0] d);begin rom[idx]=d;idx=idx+1;end endtask
    task put(input [15:0] a,input [7:0] d);begin emit('ha9);emit(d);emit('h8d);emit(a[7:0]);emit(a[15:8]);end endtask
    task read_pad(input [15:0] a);begin
        put('h4016,1);put('h4016,0);emit('had);emit('h16);emit('h40);
        emit('h29);emit(1);emit('h8d);emit(a[7:0]);emit(a[15:8]);emit('hea);
    end endtask
    task command(input [1:0] op,input [6:0] budget,input [31:0] target,input [11:0] pad,input bit refused);
        logic [31:0] prior_frame;
        logic [127:0] prior_cpu;
        logic [144:0] prior_devices;
        logic [43:0] prior_context;
        begin
            @(negedge clk);if(!cmd_ready)$fatal(1,"command not ready");
            prior_frame=published_frame;prior_cpu=published_cpu;prior_devices=published_devices;prior_context=context_state;
            cmd_valid=1;cmd_op=op;cmd_steps=budget;cmd_target=target;cmd_dot=op==0;cmd_context={pad,12'b0,9'b0,9'b0,2'b00};
            tick();@(negedge clk);cmd_valid=0;waits=0;
            while(!cmd_done)begin
                if(published_frame!==prior_frame||published_cpu!==prior_cpu||published_devices!==prior_devices)
                    $fatal(1,"speculative publication");
                tick();waits=waits+1;if(waits>100000)$fatal(1,"command timeout");
            end
            if(cmd_rejected!==refused)$fatal(1,"command rejection op %d budget %d target %d",op,budget,target);
            if(refused&&(published_frame!==prior_frame||published_cpu!==prior_cpu||published_devices!==prior_devices||
                cpu_state!==prior_cpu||device_state!==prior_devices||frame!==prior_frame||context_state!==prior_context))
                $fatal(1,"rejected command changed boundary state");
            commands=commands+1;
        end
    endtask
    task peek(input [15:0] addr,input [31:0] expected);
      begin @(negedge clk);if(!cmd_ready||!host_ready)$fatal(1,"peek not idle");
        peek_valid=1;host_address=addr;tick();@(negedge clk);peek_valid=0;
        waits=0;while(!host_done)begin tick();waits=waits+1;if(waits>1000)$fatal(1,"peek timeout");end
        if(host_rejected||host_data!==expected)$fatal(1,"peek mismatch %h %h %h",addr,host_data,expected);
        checks=checks+1;
      end
    endtask
    logic [31:0] expected[0:49279];
    logic [127:0] checkpoint_cpu;
    logic [144:0] checkpoint_devices;
    initial begin
        for(i=0;i<32768;i=i+1)rom[i]='hea;
        // Four independent eight-instruction slices, each identical except
        // canonical WRAM destination. Controller state controls the result.
        read_pad('h0010);read_pad('h0011);read_pad('h0012);read_pad('h0013);
        // Follow with six distinct pages to force conservative admission abort.
        for(i=0;i<6;i=i+1)put(16'h1000+i*128,8'h77);
        emit('hdb);
        rom['h7ffc]=0;rom['h7ffd]='h80;
        repeat(3)tick();@(negedge clk);system_reset=0;
        while(!cmd_ready)tick();
        for(i=0;i<49280;i=i+1)expected[i]=32'(i)*32'h9e3779b9;
        command(0,8,0,12'h800,0);expected[4][7:0]=1;
        command(0,8,0,12'h000,0);expected[4][15:8]=0;
        command(0,8,0,12'h800,0);expected[4][23:16]=1;
        command(0,8,0,12'h000,0);expected[4][31:24]=0;
        if(published_frame!==4||allocated_pages!==4)$fatal(1,"four slices");
        command(0,1,0,0,1); // window full
        peek(4,expected[4]);
        command(1,0,1,0,0);if(pad1!==12'h800)$fatal(1,"rewind context");expected[4]=32'(4)*32'h9e3779b9;expected[4][7:0]=1;
        peek(4,expected[4]);
        command(0,8,0,12'h800,0);expected[4][15:8]=1;
        command(0,8,0,12'h000,0);expected[4][23:16]=0;
        command(0,8,0,12'h800,0);expected[4][31:24]=1;
        for(i=0;i<49280;i=i+1)peek(i[15:0],expected[i]);
        command(2,0,4,0,0);if(allocated_pages!==0||retained_floor!==4)$fatal(1,"confirmation release");
        command(1,0,3,0,1); // confirmed history cannot rewind
        checkpoint_cpu=published_cpu;checkpoint_devices=published_devices;
        command(0,12,0,0,1); // capacity preflight abort after five pages
        if(allocated_pages!==0||published_frame!==4||published_cpu!==checkpoint_cpu||published_devices!==checkpoint_devices)
            $fatal(1,"capacity abort failed to restore");
        for(i=0;i<49280;i=i+1)peek(i[15:0],expected[i]);
        // Retry a smaller safe slice from the unchanged CPU checkpoint.
        command(0,8,0,0,0);
        if(published_frame!==5||allocated_pages!==4)$fatal(1,"safe retry");
        for(i=0;i<4;i=i+1)begin
            expected[16'h0400+i*32][7:0]='h77;
            peek(16'h0400+i*32,expected[16'h0400+i*32]);
        end
        tick();if(dot_events!=9)$fatal(1,"context event count %d",dot_events);
        $display("coordinator commands=%0d publications=%0d CPU steps=%0d physical comparisons=%0d frame=%0d floor=%0d context events=%0d",commands,publications,retirements,checks,published_frame,retained_floor,dot_events);
        $finish;
    end
endmodule
