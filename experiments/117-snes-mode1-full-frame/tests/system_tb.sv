module system_tb;
 logic clk=0,system_reset=1;always #5 clk=!clk;
 logic cmd_valid=0;logic [1:0] cmd_op=0;logic [10:0] cmd_steps=0;logic [31:0] cmd_target=0;
 wire cmd_ready,cmd_done,cmd_rejected,publish,fault,master_tick,backend_wait,boot_ready,rom_valid;
 wire [31:0] published_frame,retained_floor,raster_field;wire [127:0] published_cpu;wire [1130:0] published_devices;
 wire [6:0] allocated_pages;wire [8:0] hcount,vcount;wire force_blank;wire [3:0] brightness;wire [23:0] bg_map;wire [11:0] bg_tile;wire [29:0] scroll_x,scroll_y;wire [7:0] bg_mode;wire [3:0] main_enable;wire [21:0] rom_address;logic [7:0] rom[0:32767];wire [7:0] rom_rdata=rom[rom_address[14:0]];
 logic inspect_valid=0;logic [15:0] inspect_address=0;wire inspect_ready,inspect_done,inspect_rejected;wire [31:0] inspect_data;
 snes_mode1_core core(clk,system_reset,1'b1,cmd_valid,cmd_op,cmd_steps,cmd_target,24'b0,
 cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,published_cpu,published_devices,
 allocated_pages,master_tick,backend_wait,boot_ready,raster_field,hcount,vcount,force_blank,brightness,
 bg_map,bg_tile,scroll_x,scroll_y,bg_mode,main_enable,rom_valid,rom_address,1'b1,rom_rdata,
 inspect_valid,inspect_address,inspect_ready,inspect_done,inspect_rejected,inspect_data);
 logic [31:0] saved[0:49439];logic render_start=0;
 wire busy,render_done,render_rejected,pixel_valid;wire [7:0] pixel_x,pixel_y;wire [14:0] pixel;wire [15:0] rend_addr;
 wire [31:0] rend_data=saved[rend_addr];
 snes_mode1_frame renderer(clk,system_reset,render_start,bg_map,bg_tile,scroll_x,scroll_y,bg_mode,main_enable,force_blank,brightness,busy,render_done,render_rejected,pixel_valid,pixel_x,pixel_y,pixel,rend_addr,rend_data);
 integer waits,ticks=0,fd=0,read_fd=0,checks=0,slices=0,pixels=0;string romfile,capture,read_capture;
 logic [127:0] saved_cpu;logic [1130:0] saved_devices;integer restart_frame;
 always @(posedge clk)if(!system_reset)begin
  if(fault)$fatal(1,"fault CPU=%h address=%h",core.cpu_state,core.core.cpu_address);
  if(master_tick)ticks<=ticks+1;
  if(pixel_valid)begin
   if(pixel_x!==8'(pixels%256)||pixel_y!==8'(pixels/256))$fatal(1,"pixel ordering");
   $fdisplay(fd,"%04h",pixel);pixels<=pixels+1;
  end
 end
 task tick;begin @(posedge clk);#1;end endtask
 task command(input [1:0] op,input [10:0] budget,input [31:0] target);
 begin @(negedge clk);if(!cmd_ready)$fatal(1,"not ready");cmd_op=op;cmd_steps=budget;cmd_target=target;cmd_valid=1;
 tick();@(negedge clk);cmd_valid=0;waits=0;while(!cmd_done)begin tick();waits++;if(waits>1000000)$fatal(1,"command timeout");end
 if(cmd_rejected)$fatal(1,"command rejected op=%d frame=%d allocated=%d",op,published_frame,allocated_pages);end endtask
 task peek(input [15:0] a);begin
 @(negedge clk);if(!inspect_ready)$fatal(1,"inspect busy");inspect_valid=1;inspect_address=a;tick();@(negedge clk);inspect_valid=0;
 while(!inspect_done)tick();if(inspect_rejected)$fatal(1,"inspect rejected");checks++;end endtask
 initial begin
 if(!$value$plusargs("rom=%s",romfile))$fatal(1,"ROM");$readmemh(romfile,rom);
 if(!$value$plusargs("capture=%s",capture))$fatal(1,"capture");fd=$fopen(capture,"w");
 if(!$value$plusargs("read_capture=%s",read_capture))$fatal(1,"readback");read_fd=$fopen(read_capture,"w");
 repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
 while(!published_cpu[121])begin restart_frame=published_frame;command(0,64,0);slices++;if(slices>100)$fatal(1,"boot slices");
  if(!published_cpu[121])command(2,0,published_frame);
 end
 if(force_blank||main_enable!=15||bg_mode[2:0]!=1)$fatal(1,"display contract");
 peek('h10);if(inspect_data!==32'h30001414)$fatal(1,"OAM low read %h",inspect_data);
 peek('h11);if(inspect_data!==32'h00000210)$fatal(1,"OAM high mirror %h",inspect_data);
 peek('h12);if(inspect_data[15:0]!==16'h1414)$fatal(1,"OAM wrap %h",inspect_data);
 saved_cpu=published_cpu;saved_devices=published_devices;
 for(integer i=0;i<49440;i++)begin peek(i[15:0]);saved[i]=inspect_data;end
 for(integer i=0;i<136;i++)if(saved[16'hc080+i]!=={rom[16'h1203+4*i],rom[16'h1202+4*i],rom[16'h1201+4*i],rom[16'h1200+4*i]})$fatal(1,"OAM memory mismatch %d %h",i,saved[16'hc080+i]);
 command(1,0,restart_frame);command(0,64,0);
 if(published_cpu!==saved_cpu||published_devices!==saved_devices)$fatal(1,"CPU/device replay");
 for(integer i=0;i<49440;i++)begin peek(i[15:0]);if(inspect_data!==saved[i])$fatal(1,"memory replay %d",i);end
 command(2,0,published_frame);
 for(integer i=0;i<10;i++)$fdisplay(read_fd,"%02h",saved['h10+i/4][(i%4)*8+:8]);
 $fclose(read_fd);
 @(negedge clk);render_start=1;tick();@(negedge clk);render_start=0;
 while(!render_done)tick();if(render_rejected||pixels!==57344)$fatal(1,"pixel count %d",pixels);
 $fclose(fd);$display("original full Mode1 boot %d slices, 544 OAM bytes, 10 readback bytes, %d memory checks, %d ticks, %d pixels",slices,checks,ticks,pixels);
 $finish;
 end
endmodule
