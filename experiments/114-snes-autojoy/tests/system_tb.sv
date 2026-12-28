module system_tb;
 logic clk=0,system_reset=1;always #5 clk=!clk;
 logic cmd_valid=0;logic [1:0] cmd_op=0;logic [10:0] cmd_steps=0;logic [31:0] cmd_target=0;logic [23:0] cmd_context=0;
 wire cmd_ready,cmd_done,cmd_rejected,publish,fault,master_tick,backend_wait,boot_ready,rom_valid;
 wire [31:0] published_frame,retained_floor,raster_field;wire [127:0] published_cpu;wire [930:0] published_devices;
 wire [6:0] allocated_pages;wire [8:0] hcount,vcount;wire force_blank,bg_enabled;wire [14:0] bg_map_base,bg_tile_base;
 wire [9:0] bg_scroll_x,bg_scroll_y;wire [21:0] rom_address;logic [7:0] rom[0:32767];wire [7:0] rom_rdata=rom[rom_address[14:0]];
 logic inspect_valid=0;logic [15:0] inspect_address=0;wire inspect_ready,inspect_done,inspect_rejected;wire [31:0] inspect_data;
 snes_autojoy_core core(clk,system_reset,1'b1,cmd_valid,cmd_op,cmd_steps,cmd_target,cmd_context,
 cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,published_cpu,published_devices,
 allocated_pages,master_tick,backend_wait,boot_ready,raster_field,hcount,vcount,force_blank,
 bg_map_base,bg_tile_base,bg_scroll_x,bg_scroll_y,bg_enabled,rom_valid,rom_address,1'b1,rom_rdata,
 inspect_valid,inspect_address,inspect_ready,inspect_done,inspect_rejected,inspect_data);
 integer waits,ticks=0,fd=0,checks=0;string romfile,capture;logic [127:0] saved_cpu;logic [930:0] saved_devices;
 logic [31:0] saved[0:49279];
 always @(posedge clk)if(!system_reset)begin
  if(fault)$fatal(1,"fault CPU=%h address=%h",core.cpu_state,core.core.cpu_address);
  if(master_tick)ticks<=ticks+1;
 end
 task tick;begin @(posedge clk);#1;end endtask
 task command(input [1:0] op,input [10:0] budget,input [31:0] target,input [23:0] pads);
 begin @(negedge clk);if(!cmd_ready)$fatal(1,"not ready");cmd_op=op;cmd_steps=budget;cmd_target=target;cmd_context=pads;cmd_valid=1;
 tick();@(negedge clk);cmd_valid=0;waits=0;while(!cmd_done)begin tick();waits++;if(waits>1000000)$fatal(1,"command timeout");end
 if(cmd_rejected)$fatal(1,"command rejected op=%d frame=%d",op,published_frame);end endtask
 task peek(input [15:0] a);begin
 @(negedge clk);if(!inspect_ready)$fatal(1,"inspect busy");inspect_valid=1;inspect_address=a;tick();@(negedge clk);inspect_valid=0;
 while(!inspect_done)tick();if(inspect_rejected)$fatal(1,"inspect rejected");checks++;end endtask
 task check_result(input [31:0] expected,input [7:0] count,input logic capture_now);
 begin peek('h10);if(inspect_data[7:0]!==count)$fatal(1,"field count %h",inspect_data);
 peek('h14);if(inspect_data!==expected)$fatal(1,"joy result %h expected %h",inspect_data,expected);
 if(capture_now&&fd)for(integer j=0;j<4;j++)$fdisplay(fd,"%02h",inspect_data[j*8+:8]);
 peek('h15);if(inspect_data!==0)$fatal(1,"unconnected lines %h",inspect_data);
 if(capture_now&&fd)for(integer j=0;j<4;j++)$fdisplay(fd,"%02h",inspect_data[j*8+:8]);
 end endtask
 initial begin
 if(!$value$plusargs("rom=%s",romfile))$fatal(1,"ROM");$readmemh(romfile,rom);
 if($value$plusargs("capture=%s",capture))fd=$fopen(capture,"w");
 repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
 command(0,64,0,0);if(!published_cpu[121])$fatal(1,"not WAI");
 command(3,1024,0,24'ha5c711);check_result('h7110a5c0,1,1);
 command(3,1024,0,24'h204108);check_result('h10802040,2,0);
 command(1,0,2,0);check_result('h7110a5c0,1,0);
 command(3,1024,0,24'h800095);check_result('h09508000,2,1);
 saved_cpu=published_cpu;saved_devices=published_devices;
 for(integer i=0;i<49280;i++)begin peek(i[15:0]);saved[i]=inspect_data;end
 command(1,0,2,0);command(3,1024,0,24'h800095);
 if(published_cpu!==saved_cpu||published_devices!==saved_devices)$fatal(1,"replay checkpoint");
 for(integer i=0;i<49280;i++)begin peek(i[15:0]);if(inspect_data!==saved[i])$fatal(1,"replay word %d",i);end
 if(fd)$fclose(fd);$display("actual CPU autojoy NMI: 2 pads, wrong prediction corrected, %d physical word checks, %d virtual ticks",checks,ticks);$finish;
 end
endmodule
