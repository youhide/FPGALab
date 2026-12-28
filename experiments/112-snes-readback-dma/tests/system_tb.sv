module system_tb;
    logic clk=0,system_reset=1;always #5 clk=!clk;
    logic cmd_valid=0;
    logic [1:0] cmd_op=0;
    logic [8:0] cmd_steps=0;
    logic [31:0] cmd_target=0;
    wire cmd_ready,cmd_done,cmd_rejected,publish,fault,master_tick,backend_wait,boot_ready,rom_valid;
    wire [31:0] published_frame,retained_floor,raster_field;
    wire [127:0] published_cpu;
    wire [738:0] published_devices;
    wire [6:0] allocated_pages;
    wire [8:0] hcount,vcount;
    wire force_blank,bg_enabled;
    wire [14:0] bg_map_base,bg_tile_base;
    wire [9:0] bg_scroll_x,bg_scroll_y;
    wire [21:0] rom_address;
    logic [7:0] rom[0:32767];
    wire [7:0] rom_rdata=rom[rom_address[14:0]];
    logic inspect_valid=0;
    logic [15:0] inspect_address=0;
    wire inspect_ready,inspect_done,inspect_rejected;
    wire [31:0] inspect_data;
    snes_readback_core core(clk,system_reset,1'b1,cmd_valid,cmd_op,cmd_steps,cmd_target,24'b0,
        cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,published_cpu,published_devices,
        allocated_pages,master_tick,backend_wait,boot_ready,raster_field,hcount,vcount,force_blank,
        bg_map_base,bg_tile_base,bg_scroll_x,bg_scroll_y,bg_enabled,rom_valid,rom_address,1'b1,rom_rdata,
        inspect_valid,inspect_address,inspect_ready,inspect_done,inspect_rejected,inspect_data);
    integer i,waits,checks=0,ticks=0,dma_reads=0,dma_writes=0,run_index,slices=0;
    logic [31:0] baseline[0:49279],expected[0:49279];
    logic [127:0] final_cpu;
    logic [738:0] final_devices;
    string romfile,capture;integer fd=0;
    always @(posedge clk)if(!system_reset)begin
        if(fault)$fatal(1,"readback fault CPU=%h address=%h",core.cpu_state,core.core.cpu_address);
        if(master_tick)ticks<=ticks+1;
        if(core.core.dma_owner&&core.core.dma_valid&&core.core.shared_ready)begin
            if(core.core.dma_write)dma_writes<=dma_writes+1;else dma_reads<=dma_reads+1;
        end
    end
    task tick;begin @(posedge clk);#1;end endtask
    task command(input [1:0] op,input [8:0] budget,input [31:0] target);
      begin @(negedge clk);if(!cmd_ready)$fatal(1,"command not ready");cmd_op=op;cmd_steps=budget;cmd_target=target;cmd_valid=1;
        tick();@(negedge clk);cmd_valid=0;waits=0;
        while(!cmd_done)begin tick();waits=waits+1;if(waits>1000000)$fatal(1,"command timeout");end
        if(cmd_rejected)$fatal(1,"command rejected op=%d frame=%d",op,published_frame);
      end
    endtask
    task peek(input [15:0] addr,input [31:0] value);
      begin @(negedge clk);if(!inspect_ready)$fatal(1,"inspect not ready");inspect_valid=1;inspect_address=addr;tick();
        @(negedge clk);inspect_valid=0;waits=0;while(!inspect_done)begin tick();waits=waits+1;if(waits>1000)$fatal(1,"inspect timeout");end
        if(inspect_rejected||inspect_data!==value)$fatal(1,"word %h got %h want %h",addr,inspect_data,value);checks=checks+1;
        // Emit only the independently comparable actual readback bytes,
        // from the final replay and actual memory-owner response.
        if(run_index==1&&fd)begin
            for(integer j=0;j<4;j=j+1)
                if((addr*4+j>=16'h0040&&addr*4+j<16'h004e)||
                   (addr*4+j>=16'h0050&&addr*4+j<16'h0058)||
                   (addr*4+j>=16'h0200&&addr*4+j<16'h0208)||
                   (addr*4+j>=16'h0210&&addr*4+j<16'h0214))
                    $fdisplay(fd,"%02h",inspect_data[j*8+:8]);
        end
      end
    endtask
    task byte_expected(input integer a,input [7:0] v);begin expected[a/4][(a%4)*8+:8]=v;end endtask
    initial begin
        if(!$value$plusargs("rom=%s",romfile))$fatal(1,"rom path");$readmemh(romfile,rom);
        if($value$plusargs("capture=%s",capture))begin fd=$fopen(capture,"w");if(fd==0)$fatal(1,"capture");end
        for(i=0;i<49280;i=i+1)begin baseline[i]=32'(i)*32'h9e3779b9;expected[i]=baseline[i];end
        expected['h10]=32'h12341234;expected['h11]=32'h9abc5678;
        byte_expected('h48,'h12);byte_expected('h49,'h34);byte_expected('h4a,'h12);byte_expected('h4b,'h34);
        byte_expected('h4c,'h56);byte_expected('h4d,'h78);
        expected['h14]=32'h3412ffd5;expected['h15]=32'h24681357;byte_expected('h60,'ha5);
        expected['h80]=32'h56781234;expected['h81]=32'hdef09abc;expected['h84]=32'h3412ffd5;
        expected['h8000]=32'h56781234;expected['h8001]=32'hdef09abc;expected['h800c]=32'h24681357;
        expected['hc000][15:0]='h3412;expected['hc07f][31:16]='h7fd5;
        repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
        for(run_index=0;run_index<2;run_index=run_index+1)begin
            slices=0;
            while(!published_cpu[121])begin command(0,64,0);slices=slices+1;if(slices>4)$fatal(1,"slice limit");end
            if(run_index==0)begin final_cpu=published_cpu;final_devices=published_devices;end
            else if(published_cpu!==final_cpu||published_devices!==final_devices)$fatal(1,"checkpoint replay");
            for(i=0;i<49280;i=i+1)peek(i[15:0],expected[i]);
            if(run_index==0)begin command(1,0,0);for(i=0;i<49280;i=i+1)peek(i[15:0],baseline[i]);end
        end
        if(dma_reads!==24||dma_writes!==24)$fatal(1,"DMA count");
        if(fd)$fclose(fd);
        $display("readback slices=%0d per-run reversed DMA bytes=12 physical checks=%0d total ticks=%0d",slices,checks,ticks);
        $finish;
    end
endmodule
