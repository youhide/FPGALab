module hdma_replay_tb;
 logic clk=0,system_reset=1;always #5 clk=!clk;
 logic cmd_valid=0;logic [1:0] cmd_op=0;logic [10:0] cmd_steps=0;logic [31:0] cmd_target=0;
 wire cmd_ready,cmd_done,cmd_rejected,publish,fault,master_tick,backend_wait,boot_ready,rom_valid;
 wire [31:0] published_frame,retained_floor,raster_field;wire [127:0] published_cpu;wire [1802:0] published_devices;
 wire [6:0] allocated_pages;wire [8:0] hcount,vcount;wire force_blank;wire [3:0] brightness;wire [23:0] bg_map;wire [11:0] bg_tile;wire [29:0] scroll_x,scroll_y;wire [7:0] bg_mode;wire [3:0] main_enable;wire [21:0] rom_address;logic [7:0] rom[0:32767];wire [7:0] rom_rdata=rom[rom_address[14:0]];
 logic inspect_valid=0;logic [16:0] inspect_address=0;wire inspect_ready,inspect_done,inspect_rejected;wire [31:0] inspect_data;
 snes_apu_core core(clk,system_reset,1'b1,cmd_valid,cmd_op,cmd_steps,cmd_target,24'b0,
 cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,published_cpu,published_devices,
 allocated_pages,master_tick,backend_wait,boot_ready,raster_field,hcount,vcount,force_blank,brightness,
 bg_map,bg_tile,scroll_x,scroll_y,bg_mode,main_enable,rom_valid,rom_address,1'b1,rom_rdata,
 inspect_valid,inspect_address,inspect_ready,inspect_done,inspect_rejected,inspect_data);
 logic [31:0] saved[0:65823];logic render_start=0;
 wire busy,render_done,render_rejected,pixel_valid;wire [7:0] pixel_x,pixel_y;wire [14:0] pixel;wire [15:0] rend_addr;
 wire [31:0] rend_data=saved[rend_addr];
 logic [29:0] line_x[0:223],line_y[0:223],saved_x[0:223],saved_y[0:223];
 logic capture_lines=0,replay_lines=0;integer lines=0,hdma_writes=0;
 always @(posedge clk)if(capture_lines&&master_tick&&raster_field==1&&hcount==0&&core.core.subdot==0&&vcount>=1&&vcount<=224)begin
  if(replay_lines&&(scroll_x!==saved_x[vcount-1]||scroll_y!==saved_y[vcount-1]))$fatal(1,"HDMA line replay %d",vcount);
  line_x[vcount-1]<=scroll_x;line_y[vcount-1]<=scroll_y;lines<=lines+1;
 end
 always @(posedge clk)if(core.core.hdma_owner&&core.core.hdma_valid&&core.core.hdma_write&&core.core.shared_ready)hdma_writes<=hdma_writes+1;
 snes_mode1_frame renderer(clk,system_reset,render_start,bg_map,bg_tile,line_x[pixel_y],line_y[pixel_y],bg_mode,main_enable,force_blank,brightness,busy,render_done,render_rejected,pixel_valid,pixel_x,pixel_y,pixel,rend_addr,rend_data);
 integer waits,ticks=0,fd=0,read_fd=0,checks=0,slices=0,pixels=0;string romfile,capture,read_capture;
 logic [127:0] saved_cpu;logic [1802:0] saved_devices;integer restart_frame;
 always @(posedge clk)if(!system_reset)begin
  if(fault)$fatal(1,"fault CPU=%h address=%h",core.cpu_state,core.core.cpu_address);
  if(core.aram_valid&&(master_tick||core.guest_valid))$fatal(1,"APU/normal memory conflict");
  if(core.core.hdma_owner&&core.core.dma_owner||core.core.hdma_tick&&core.core.pacer_tick)$fatal(1,"conflicting bus owners");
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
 task peek(input [16:0] a);begin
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
 // First NMI occurs in the original boot field before HDMA init; the
 // next field initializes both table walkers and supplies actual line state.
 command(2,0,published_frame);
 command(3,1024,0);command(2,0,published_frame);restart_frame=published_frame;
 capture_lines=1;command(3,1024,0);capture_lines=0;
 if(lines!=224)$fatal(1,"line samples %d",lines);
 for(integer i=0;i<224;i++)begin
  saved_x[i]=line_x[i];saved_y[i]=line_y[i];
  if(line_x[i][9:0]!==10'(i==0?259:i==1?268:i==2?276:i==3?284:i<64?292:320)||
     line_y[i][19:10]!==10'(i==0?257:i==1?265:i<66?273:296))$fatal(1,"line state %d %h %h",i,line_x[i],line_y[i]);
 end
 peek('h18);if(inspect_data[7:0]!=2)$fatal(1,"NMI field counter");
 peek('h1c);if(inspect_data!==32'h2b00c010)$fatal(1,"HDMA table register readback %h",inspect_data);
 peek('h1d);if(inspect_data[15:0]!==16'h00c0)$fatal(1,"HDMA line counter readback %h",inspect_data);
 saved_cpu=published_cpu;saved_devices=published_devices;
 for(integer i=0;i<65824;i++)begin peek(i[16:0]);saved[i]=inspect_data;end
 for(integer i=0;i<136;i++)if(saved[16'hc080+i]!=={rom[16'h1203+4*i],rom[16'h1202+4*i],rom[16'h1201+4*i],rom[16'h1200+4*i]})$fatal(1,"OAM memory mismatch %d %h",i,saved[16'hc080+i]);
 command(1,0,restart_frame);capture_lines=1;replay_lines=1;command(3,1024,0);capture_lines=0;
 if(lines!=448)$fatal(1,"replay line samples");
 if(published_cpu!==saved_cpu||published_devices!==saved_devices)$fatal(1,"CPU/device replay");
 for(integer i=0;i<65824;i++)begin peek(i[16:0]);if(inspect_data!==saved[i])$fatal(1,"memory replay %d",i);end
 command(2,0,published_frame);
 for(integer i=0;i<6;i++)$fdisplay(read_fd,"%02h",saved['h1c+i/4][(i%4)*8+:8]);
 $fclose(read_fd);
 @(negedge clk);render_start=1;tick();@(negedge clk);render_start=0;
 while(!render_done)tick();if(render_rejected||pixels!==57344)$fatal(1,"pixel count %d",pixels);
 $fclose(fd);$display("original HDMA boot %d slices, 448 line snapshots including replay, %d writes, %d memory checks, %d ticks, %d pixels",slices,hdma_writes,checks,ticks,pixels);
 $finish;
 end
endmodule
