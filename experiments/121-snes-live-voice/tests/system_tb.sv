module system_tb;
 logic clk=0,system_reset=1;always #5 clk=!clk;
 logic cmd_valid=0;logic [1:0] cmd_op=0;logic [10:0] cmd_steps=0;logic [31:0] cmd_target=0;logic [23:0] cmd_context=0;
 wire cmd_ready,cmd_done,cmd_rejected,publish,fault,master_tick,backend_wait,boot_ready,rom_valid;
 wire [31:0] published_frame,retained_floor,raster_field;wire [127:0] published_cpu;wire [2282:0] published_devices;
 wire [6:0] allocated_pages;wire [8:0] hcount,vcount;wire force_blank;wire [3:0] brightness;
 wire [23:0] bg_map;wire [11:0] bg_tile;wire [29:0] scroll_x,scroll_y;wire [7:0] bg_mode;wire [3:0] main_enable;
 wire [21:0] rom_address;logic [7:0] rom[0:32767];wire [7:0] rom_rdata=rom[rom_address[14:0]];
 logic inspect_valid=0;logic [16:0] inspect_address=0;wire inspect_ready,inspect_done,inspect_rejected;wire [31:0] inspect_data;
 wire pcm_valid;logic pcm_ready=1;wire signed [15:0] pcm_l,pcm_r;wire [31:0] pcm_frame;
 snes_voice_core core(clk,system_reset,1'b1,cmd_valid,cmd_op,cmd_steps,cmd_target,cmd_context,
 cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,published_cpu,published_devices,
 allocated_pages,master_tick,backend_wait,boot_ready,raster_field,hcount,vcount,force_blank,brightness,
 bg_map,bg_tile,scroll_x,scroll_y,bg_mode,main_enable,rom_valid,rom_address,1'b1,rom_rdata,
 inspect_valid,inspect_address,inspect_ready,inspect_done,inspect_rejected,inspect_data,
 pcm_valid,pcm_ready,pcm_l,pcm_r,pcm_frame);
 integer saved_nonzero,waits,slices=0,boot_frame,ticks=0,checks=0,fd=0,confirmed=0,nonzero_confirmed=0,nonzero_candidate=0;
 logic capture=0;string romfile,pcm_capture;logic [31:0] saved[0:65823];logic [127:0] saved_cpu;logic [2282:0] saved_devices;
 logic signed [15:0] stalled_l,stalled_r;logic [31:0] stalled_frame;
 always @(posedge clk)if(!system_reset)begin
  if(fault)$fatal(1,"fault CPU=%h SPCphase=%d DSPphase=%d hdma=%d audiofault=%d",core.cpu_state,core.core.apu.phase,core.core.apu.dsp.state,core.core.hdma.phase,core.pcm_fault);
  if(master_tick)ticks<=ticks+1;
  if(core.core.apu.apu_busy&&(master_tick||core.guest_valid))$fatal(1,"APU ownership/rate violation");
  if(core.pcm_valid&&(core.pcm_left!=0||core.pcm_right!=0))nonzero_candidate<=nonzero_candidate+1;
  if(pcm_valid&&pcm_ready)begin
   if((retained_floor-pcm_frame)==0||(retained_floor-pcm_frame)>8)$fatal(1,"unconfirmed PCM escaped");
   confirmed<=confirmed+1;
   if(pcm_l!=0||pcm_r!=0)nonzero_confirmed<=nonzero_confirmed+1;
   if(capture)$fdisplay(fd,"%04h %04h",pcm_l,pcm_r);
  end
 end
 task tick;begin @(posedge clk);#1;end endtask
 task command(input [1:0] op,input [10:0] budget,input [31:0] target,input [23:0] pads);
 begin @(negedge clk);if(!cmd_ready)$fatal(1,"not ready");cmd_op=op;cmd_steps=budget;cmd_target=target;cmd_context=pads;cmd_valid=1;
 tick();@(negedge clk);cmd_valid=0;waits=0;while(!cmd_done)begin tick();waits++;if(waits>1000000)$fatal(1,"command timeout");end
 if(cmd_rejected)$fatal(1,"command rejected op=%d frame=%d",op,published_frame);end endtask
 task peek(input [16:0] addr);begin
 @(negedge clk);if(!inspect_ready)$fatal(1,"inspect busy");inspect_valid=1;inspect_address=addr;tick();@(negedge clk);inspect_valid=0;
 while(!inspect_done)tick();if(inspect_rejected)$fatal(1,"inspect rejected");checks++;end endtask
 task drained;begin while(core.audio_history.next_emit!=retained_floor)tick();end endtask
 initial begin
 if(!$value$plusargs("rom=%s",romfile))$fatal(1,"ROM");$readmemh(romfile,rom);
 if(!$value$plusargs("pcm=%s",pcm_capture))$fatal(1,"PCM");fd=$fopen(pcm_capture,"w");
 repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
 while(!published_cpu[121])begin command(0,64,0,0);slices++;if(slices>200)$fatal(1,"boot slices");command(2,0,published_frame,0);drained();end
 if(nonzero_confirmed||nonzero_candidate)$fatal(1,"sound before key-on");
 peek('h18);if(inspect_data[7:0]!==8'ha5)$fatal(1,"boot marker");
 boot_frame=published_frame;
 // Speculate pressed, let the real DSP finish, then roll back. No PCM
 // from either unconfirmed field may leave the history.
 command(3,1024,0,24'h800000);command(3,1024,0,0);
 if(nonzero_candidate==0||nonzero_confirmed!=0||pcm_valid)$fatal(1,"speculative sound guard");
 saved_cpu=published_cpu;saved_devices=published_devices;
 for(integer i=0;i<65824;i++)begin peek(i[16:0]);saved[i]=inspect_data;end
 saved_nonzero=nonzero_candidate;command(1,0,boot_frame,0);
 command(3,1024,0,0);command(3,1024,0,0);
 if(nonzero_candidate!=saved_nonzero||nonzero_confirmed||pcm_valid)$fatal(1,"silent corrected branch leaked prior PCM");
 command(1,0,boot_frame,0);
 // Corrected path is a real button press replay. Compare the entire
 // resulting CPU/device/memory state, then permit only confirmed delivery.
 command(3,1024,0,24'h800000);command(3,1024,0,0);
 if(published_cpu!==saved_cpu||published_devices!==saved_devices)$fatal(1,"live DSP checkpoint replay");
 for(integer i=0;i<65824;i++)begin peek(i[16:0]);if(inspect_data!==saved[i])$fatal(1,"memory replay %d",i);end
 if(nonzero_confirmed!=0||pcm_valid)$fatal(1,"PCM escaped before confirmation");
 @(negedge clk);pcm_ready=0;capture=1;
 command(2,0,published_frame,0);while(!pcm_valid)tick();
 stalled_l=pcm_l;stalled_r=pcm_r;stalled_frame=pcm_frame;
 repeat(17)begin tick();if(!pcm_valid||pcm_l!==stalled_l||pcm_r!==stalled_r||pcm_frame!==stalled_frame)$fatal(1,"confirmed PCM stall");end
 @(negedge clk);pcm_ready=1;drained();capture=0;
 if(nonzero_confirmed==0||nonzero_candidate!=2*nonzero_confirmed)$fatal(1,"duplicate/missing PCM candidate=%d confirmed=%d",nonzero_candidate,nonzero_confirmed);
 $fclose(fd);$display("live DSP boot %d slices; %d actual nonzero stereo candidates / %d confirmed once; %d memory checks; %d ticks; %d total confirmed samples",slices,nonzero_candidate,nonzero_confirmed,checks,ticks,confirmed);
 $finish;
 end
endmodule
