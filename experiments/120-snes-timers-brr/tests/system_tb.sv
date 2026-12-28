module system_tb;
 logic clk=0,system_reset=1;always #5 clk=!clk;
 logic cmd_valid=0;logic [1:0] cmd_op=0;logic [10:0] cmd_steps=0;logic [31:0] cmd_target=0;
 wire cmd_ready,cmd_done,cmd_rejected,publish,fault,master_tick,backend_wait,boot_ready,rom_valid;
 wire [31:0] published_frame,retained_floor,raster_field;wire [127:0] published_cpu;wire [2026:0] published_devices;
 wire [6:0] allocated_pages;wire [8:0] hcount,vcount;wire force_blank;wire [3:0] brightness;
 wire [23:0] bg_map;wire [11:0] bg_tile;wire [29:0] scroll_x,scroll_y;wire [7:0] bg_mode;wire [3:0] main_enable;
 wire [21:0] rom_address;logic [7:0] rom[0:32767];wire [7:0] rom_rdata=rom[rom_address[14:0]];
 logic inspect_valid=0;logic [16:0] inspect_address=0;wire inspect_ready,inspect_done,inspect_rejected;wire [31:0] inspect_data;
 snes_audio_core core(clk,system_reset,1'b1,cmd_valid,cmd_op,cmd_steps,cmd_target,24'b0,
 cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,published_cpu,published_devices,
 allocated_pages,master_tick,backend_wait,boot_ready,raster_field,hcount,vcount,force_blank,brightness,
 bg_map,bg_tile,scroll_x,scroll_y,bg_mode,main_enable,rom_valid,rom_address,1'b1,rom_rdata,
 inspect_valid,inspect_address,inspect_ready,inspect_done,inspect_rejected,inspect_data);
 integer waits,slices=0,ticks=0,apu_ticks=0,reads=0,writes=0,stalls=0,checks=0,fd=0;
 string romfile,capture,pcm_capture;integer pcm_fd=0,pcm_count=0;logic decode_start=0;wire decode_busy,decode_done,decode_rejected,truncated,end_seen,sample_valid;wire signed [15:0] pcm;wire [15:0] brr_addr;logic [31:0] saved[0:65823];logic [127:0] saved_cpu;logic [2026:0] saved_devices;
 wire [7:0] brr_data=saved[17'h0c120+{3'b0,brr_addr[15:2]}][brr_addr[1:0]*8+:8];
 snes_brr_snapshot decoder(clk,system_reset,decode_start,core.core.apu.dsp.regfile[10],core.core.apu.dsp.regfile[4],16'd128,decode_busy,decode_done,decode_rejected,truncated,end_seen,sample_valid,pcm,brr_addr,brr_data);
 always @(posedge clk)if(sample_valid)begin $fdisplay(pcm_fd,"%04h",pcm);pcm_count<=pcm_count+1;end
 integer restart_frame, t0, a0, dt, da;logic [7:0] value;logic mid_checked=0;
 always @(posedge clk)if(!system_reset)begin
  if(fault)$fatal(1,"fault CPU=%h APUphase=%d SPCPC=%h opcode=%h mainbus=%h SPCbus=%h",core.cpu_state,core.core.apu.phase,core.core.apu.pc,core.core.apu.opcode,core.core.cpu_address,core.aram_address);
  if(master_tick)ticks<=ticks+1;
  if(core.core.apu.apu_tick)apu_ticks<=apu_ticks+1;
  if(core.aram_valid)begin
   stalls<=stalls+1;
   if(master_tick||core.guest_valid)$fatal(1,"ARAM ownership/rate violation");
   if(core.aram_ready)begin if(core.aram_write)writes<=writes+1;else reads<=reads+1;end
  end
 end
 task tick;begin @(posedge clk);#1;end endtask
 task command(input [1:0] op,input [10:0] budget,input [31:0] target);
 begin @(negedge clk);if(!cmd_ready)$fatal(1,"not ready");cmd_op=op;cmd_steps=budget;cmd_target=target;cmd_valid=1;
 tick();@(negedge clk);cmd_valid=0;waits=0;while(!cmd_done)begin tick();waits++;if(waits>1000000)$fatal(1,"command timeout");end
 if(cmd_rejected)$fatal(1,"command rejected op=%d frame=%d allocated=%d",op,published_frame,allocated_pages);end endtask
 task peek(input [16:0] addr);begin
 @(negedge clk);if(!inspect_ready)$fatal(1,"inspect busy");inspect_valid=1;inspect_address=addr;tick();@(negedge clk);inspect_valid=0;
 while(!inspect_done)tick();if(inspect_rejected)$fatal(1,"inspect rejected");checks++;end endtask
 initial begin
 if(!$value$plusargs("rom=%s",romfile))$fatal(1,"ROM");$readmemh(romfile,rom);
 if(!$value$plusargs("capture=%s",capture))$fatal(1,"capture");fd=$fopen(capture,"w");
 if(!$value$plusargs("pcm=%s",pcm_capture))$fatal(1,"PCM capture");pcm_fd=$fopen(pcm_capture,"w");
 repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
 while(!published_cpu[121])begin
  restart_frame=published_frame;t0=ticks;a0=apu_ticks;
  if(!mid_checked&&core.core.apu.phase==3&&core.core.apu.expected>=64&&core.core.apu.expected<200)begin
   command(0,64,0);slices++;dt=ticks-t0;da=apu_ticks-a0;
   saved_cpu=published_cpu;saved_devices=published_devices;
   for(integer i=0;i<65824;i++)begin peek(i[16:0]);saved[i]=inspect_data;end
   command(1,0,restart_frame);t0=ticks;a0=apu_ticks;command(0,64,0);
   if(ticks-t0!=dt||apu_ticks-a0!=da||published_cpu!==saved_cpu||published_devices!==saved_devices)$fatal(1,"mid-upload tick or checkpoint replay");
   for(integer i=0;i<65824;i++)begin peek(i[16:0]);if(inspect_data!==saved[i])$fatal(1,"mid-upload word replay %d",i);end
   mid_checked=1;
   $display("mid-upload replay: %d master ticks, %d APU ticks, full physical image exact",dt,da);
  end else begin command(0,64,0);slices++;end
  if(slices>200)$fatal(1,"boot slices timeout PC=%h APU=%d",published_cpu[15:0],core.core.apu.phase);
  if(!published_cpu[121])command(2,0,published_frame);
 end
 if(!mid_checked)$fatal(1,"mid-upload replay not exercised");
 if(core.core.apu.phase!==14)$fatal(1,"SPC did not STOP");
 peek('h10);if(inspect_data!==32'h9910a55a)$fatal(1,"CPU received %h",inspect_data);
 peek('h11);if(inspect_data!==32'h1211105e)$fatal(1,"timer block result %h",inspect_data);
 peek('h12);if(inspect_data[23:0]!==24'h601007)$fatal(1,"DSP configuration %h",inspect_data);
 peek('h18);if(inspect_data[7:0]!==8'ha5)$fatal(1,"sentinel");
 saved_cpu=published_cpu;saved_devices=published_devices;
 for(integer i=0;i<65824;i++)begin peek(i[16:0]);saved[i]=inspect_data;end
 for(integer i=0;i<240;i++)if(saved['hc120+i/4][i%4*8+:8]!==0)$fatal(1,"clear %d",i);
 for(integer i=0;i<300;i++)if(saved['hc120+('h200+i)/4][i%4*8+:8]!==rom['h1000+i])$fatal(1,"SPC upload byte %d",i);
 for(integer i=0;i<4;i++)if(saved['hc120+('h600+i)/4][i*8+:8]!==rom['h1200+i])$fatal(1,"SPC block 2 %d",i);
 for(integer i=0;i<292;i++)if(saved['hc120+('h700+i)/4][i%4*8+:8]!==rom['h1400+i])$fatal(1,"BRR block byte %d",i);
 if(core.core.apu.dsp.regfile[10]!==7||core.core.apu.dsp.regfile[4]!==0)$fatal(1,"actual directory and source config");
 if(saved['hc120+'h400/4][15:0]!==16'h5e10)$fatal(1,"actual SPC ARAM writes %h",saved['hc120+'h400/4]);
 command(1,0,restart_frame);command(0,64,0);
 if(published_cpu!==saved_cpu||published_devices!==saved_devices)$fatal(1,"SPC/CPU checkpoint replay");
 for(integer i=0;i<65824;i++)begin peek(i[16:0]);if(inspect_data!==saved[i])$fatal(1,"memory replay %d",i);end
 for(integer i=0;i<11;i++)$fdisplay(fd,"%02h",saved['h10+i/4][(i%4)*8+:8]);
 $fclose(fd);
 command(2,0,published_frame);
 @(negedge clk);decode_start=1;tick();@(negedge clk);decode_start=0;
 while(!decode_done)tick();
 if(decode_rejected||truncated||!end_seen||pcm_count!=64)$fatal(1,"BRR snapshot output %d",pcm_count);
 $fclose(pcm_fd);
 $display("original audio boot %d slices, 596 exact uploaded bytes, actual SPC timers and DSP parameters, 11 CPU response bytes, 64 decoded samples, %d words, %d master ticks, %d APU ticks, %d reads, %d writes, %d fabric holds",slices,checks,ticks,apu_ticks,reads,writes,stalls);
 $finish;
 end
endmodule
