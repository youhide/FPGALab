module system_tb;
    logic clk=0;always #5 clk=!clk;
    logic system_reset=1,step=0,restore_valid=0,vblank=0,hblank=0,dot_tick=0;
    logic [8:0] hcount=0,vcount=0;
    logic [11:0] pad1=0,pad2=0;
    wire idle,done,fault,rejected,restore_accepted,boot_ready;
    wire reset=system_reset||!boot_ready;
    wire [127:0] cpu_state;
    wire [144:0] device_state;
    logic [127:0] restore_cpu=0;
    logic [144:0] restore_devices=0;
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
    logic host_valid=0;
    logic [2:0] host_op=0;
    logic [31:0] host_target=0;
    logic [15:0] host_address=0;
    wire host_ready,host_done,host_rejected,frame_open;
    wire [31:0] host_data,frame,retained_floor;
    wire [5:0] allocated_pages;
    snes_memory_owner owner(clk,system_reset,boot_ready,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,owner_fault,host_valid,host_op,host_target,
        host_address,host_ready,host_done,host_rejected,host_data,frame_open,frame,retained_floor,allocated_pages);
    logic [31:0] initial_mem[0:49279],final_mem[0:49279];
    logic [15:0] tile_words[0:7];
    logic [14:0] colors[0:3];
    integer i,j,col,idx=0,steps=0,waits,checks=0,write_count=0;
    always @(posedge clk)if(!reset)begin
        if(owner_fault||fault||rejected||guest_conflict)$fatal(1,"system fault");
        if(guest_valid&&guest_ready&&guest_write)write_count<=write_count+1;
    end
    task tick;begin @(posedge clk);#1;end endtask
    task emit(input [7:0] d);begin rom[idx]=d;idx=idx+1;end endtask
    task put(input [15:0] addr,input [7:0] d);
      begin emit('ha9);emit(d);emit('h8d);emit(addr[7:0]);emit(addr[15:8]);end
    endtask
    task admin(input [2:0] op,input [31:0] target,input [15:0] addr);
      begin @(negedge clk);if(!host_ready)$fatal(1,"host not ready");host_valid=1;host_op=op;host_target=target;host_address=addr;
        tick();@(negedge clk);host_valid=0;
        waits=0;while(!host_done)begin tick();waits=waits+1;if(waits>100000)$fatal(1,"admin timeout");end
        if(host_rejected)$fatal(1,"admin rejected");
      end
    endtask
    task run;
      begin
        while(!cpu_state[122])begin
            @(negedge clk);step=1;tick();@(negedge clk);step=0;waits=0;
            while(!done)begin tick();waits=waits+1;if(waits>5000)$fatal(1,"step timeout");end
            steps=steps+1;if(steps>200)$fatal(1,"missing STP");
        end
      end
    endtask
    logic [127:0] initial_cpu,final_cpu;
    logic [144:0] initial_devices,final_devices;
    initial begin
        for(i=0;i<32768;i=i+1)rom[i]='hea;
        for(i=0;i<49280;i=i+1)begin initial_mem[i]=32'(i)*32'h9e3779b9;final_mem[i]=initial_mem[i];end
        put('h0010,'ha5);
        emit('haf);emit('h10);emit(0);emit('h7e); // actual WRAM physical alias
        emit('h8d);emit('h11);emit(0);
        final_mem[4][15:0]='ha5a5;
        put('h2100,'h80);put('h2115,'h80);put('h2116,0);put('h2117,0);
        for(i=0;i<8;i=i+1)begin
            tile_words[i]=0;
            for(j=0;j<8;j=j+1)begin col=(i+j)%4;tile_words[i][7-j]=col[0];tile_words[i][15-j]=col[1];end
            put('h2118,tile_words[i][7:0]);put('h2119,tile_words[i][15:8]);
            if(i%2==0)final_mem['h8000+i/2][15:0]=tile_words[i];
            else final_mem['h8000+i/2][31:16]=tile_words[i];
        end
        colors[0]=0;colors[1]='h001f;colors[2]='h03e0;colors[3]='h7c00;
        put('h2121,0);
        for(i=0;i<4;i=i+1)begin
            put('h2122,colors[i][7:0]);put('h2122,{1'b1,colors[i][14:8]});
            if(i%2==0)final_mem['hc000+i/2][15:0]={1'b0,colors[i]};
            else final_mem['hc000+i/2][31:16]={1'b0,colors[i]};
        end
        put('h2100,'h0f);emit('hdb);
        rom['h7ffc]=0;rom['h7ffd]='h80;
        repeat(3)tick();@(negedge clk);system_reset=0;
        while(!boot_ready)tick();while(!idle)tick();
        initial_cpu=cpu_state;initial_devices=device_state;
        admin(0,0,0);run();admin(2,0,0);
        if(frame!==1||allocated_pages!==3)$fatal(1,"canonical page allocation");
        final_cpu=cpu_state;final_devices=device_state;
        for(i=0;i<49280;i=i+1)begin admin(6,0,i[15:0]);if(host_data!==final_mem[i])$fatal(1,"first frame %h",i);checks=checks+1;end
        // Only the RTL journal restores the mutable physical memory.
        admin(3,0,0);
        if(frame!==0||allocated_pages!==0)$fatal(1,"rewind frame");
        for(i=0;i<49280;i=i+1)begin admin(6,0,i[15:0]);if(host_data!==initial_mem[i])$fatal(1,"rewind %h",i);checks=checks+1;end
        @(negedge clk);restore_cpu=initial_cpu;restore_devices=initial_devices;restore_valid=1;
        tick();if(!restore_accepted||cpu_state!==initial_cpu||device_state!==initial_devices)$fatal(1,"restore registers");
        @(negedge clk);restore_valid=0;
        admin(0,0,0);run();admin(2,0,0);
        if(cpu_state!==final_cpu||device_state!==final_devices||allocated_pages!==3||frame!==1)$fatal(1,"replay state");
        for(i=0;i<49280;i=i+1)begin admin(6,0,i[15:0]);if(host_data!==final_mem[i])$fatal(1,"replay %h",i);checks=checks+1;end
        $display("integrated CPU steps=%0d accepted guest writes=%0d allocated pages=%0d physical word checks=%0d",steps,write_count,allocated_pages,checks);
        $finish;
    end
endmodule
