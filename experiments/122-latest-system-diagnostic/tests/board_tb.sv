`timescale 1ns/1ps
module board_tb;
 logic clock=0,reset=1;always #10 clock=!clock;
 logic io_enable=0,fp_enable=0,io_strobe=0;logic [15:0] host_word=0;
 wire [45:0] hps_bus;assign hps_bus[31:16]=host_word;assign hps_bus[35:33]={fp_enable,io_enable,io_strobe};
 wire video_clk,ce,hs,vs,de,led,ddram_rd,ddram_we,sdram_clk,sd_clk;
 wire [12:0] arx,ary;wire [7:0] r,g,b;wire [15:0] al,ar,sdram_dq;wire [1:0] buttons;wire [6:0] user_out;
 emu dut(.CLK_50M(clock),.RESET(reset),.HPS_BUS(hps_bus),.CLK_VIDEO(video_clk),.CE_PIXEL(ce),
  .VGA_HS(hs),.VGA_VS(vs),.VGA_DE(de),.VGA_R(r),.VGA_G(g),.VGA_B(b),.LED_USER(led),.VIDEO_ARX(arx),.VIDEO_ARY(ary),
  .AUDIO_L(al),.AUDIO_R(ar),.BUTTONS(buttons),.DDRAM_RD(ddram_rd),.DDRAM_WE(ddram_we),.SDRAM_CLK(sdram_clk),
  .SDRAM_DQ(sdram_dq),.SD_SCK(sd_clk),.USER_OUT(user_out));
 integer cycles=0,checks=0,pixels=0,active=0,hcount=0,vcount=0,fd=0;
 logic capture=0,captured=0;string path;
 localparam [159:0] EXPECTED={32'hd5d7056a,32'hff063663,32'd131648,32'd1707166,16'd105,16'd66};
 localparam CONF_EXPECTED={"FPGALab System Test;;","R[0],Run self-test;","V,v122"};
 localparam CONF_LENGTH=$bits(CONF_EXPECTED)/8;
 always @(posedge clock)if(!reset&&!dut.video_reset)begin
  checks++;
  if(video_clk!==clock||arx!==13'd4||ary!==13'd3||al!==0||ar!==0||buttons!==0||
    ddram_rd!==0||ddram_we!==0||sdram_clk!==1'bz||sdram_dq!==16'bz||sd_clk!==1'bz||user_out!==7'h7f||dut.ADC_BUS!==4'bz)
    $fatal(1,"unsafe board-facing signal");
  if(dut.DDRAM_CLK!==0||dut.DDRAM_BURSTCNT!==0||dut.DDRAM_ADDR!==0||dut.DDRAM_DIN!==0||dut.DDRAM_BE!==0||
    dut.SD_MOSI!==1'bz||dut.SD_CS!==1'bz||dut.SDRAM_A!==13'bz||dut.SDRAM_BA!==2'bz||dut.SDRAM_CKE!==1'bz||
    dut.SDRAM_DQML!==1'bz||dut.SDRAM_DQMH!==1'bz||dut.SDRAM_nWE!==1'bz||dut.SDRAM_nCAS!==1'bz||dut.SDRAM_nRAS!==1'bz||dut.SDRAM_nCS!==1'bz)
    $fatal(1,"unused external interface active");
  if(ce)begin
   if(de!==(dut.x<640&&dut.y<480)||hs!==(dut.x>=656&&dut.x<752)||vs!==(dut.y>=490&&dut.y<492))$fatal(1,"raster geometry");
   if(!de&&{r,g,b}!==0)$fatal(1,"blanking pixels");
   if(dut.video.snap_pass&&!captured)begin
    if(!capture&&dut.x==0&&dut.y==0)capture=1;
    if(capture)begin
     if(dut.x!==10'(pixels%800)||dut.y!==10'(pixels/800)||dut.video.snap_observed!==EXPECTED||dut.video.snap_expected!==EXPECTED)
       $fatal(1,"frame telemetry or raster order");
     pixels++;if(hs)hcount++;if(vs)vcount++;
     if(de)begin active++;if(fd)$fwrite(fd,"%c%c%c",r,g,b);end
     if(pixels==420000)begin capture=0;captured=1;if(fd)$fclose(fd);
      if(active!=307200||hcount!=50400||vcount!=1600)$fatal(1,"frame geometry counts");end
    end
   end
  end
 end
 task start;begin @(negedge clock);io_enable=1;fp_enable=0;end endtask
 task finish;begin @(negedge clock);io_enable=0;io_strobe=0;@(negedge clock);end endtask
 task word(input [15:0] data,output [15:0] reply);
 begin @(negedge clock);host_word=data;io_strobe=1;@(negedge clock);io_strobe=0;reply=hps_bus[15:0];end endtask
 task menu_reset(input logic value);
 reg [15:0] reply;begin start();word(16'h001e,reply);word({15'b0,value},reply);
 for(integer k=1;k<8;k++)word(0,reply);finish();end endtask
 reg [15:0] ordinary;
 initial begin
  if($value$plusargs("capture=%s",path))begin fd=$fopen(path,"wb");if(!fd)$fatal(1,"capture open");$fwrite(fd,"P6\n640 480\n255\n");end
  repeat(4)@(negedge clock);
  start();word(16'h0001,ordinary);if(ordinary!==0)$fatal(1,"standard reply");word(0,ordinary);finish();
  menu_reset(0);
  start();word(16'h0014,ordinary);if(ordinary!==0)$fatal(1,"config reply");
  for(integer i=0;i<CONF_LENGTH;i++)begin word(0,ordinary);if(ordinary!=={8'b0,CONF_EXPECTED[(CONF_LENGTH-1-i)*8+:8]})$fatal(1,"config byte %d",i);end
  finish();start();word(16'h0032,ordinary);finish();if(ordinary!==0)$fatal(1,"gamma capability");
  @(negedge clock);reset=0;
  while(!led)begin @(negedge clock);cycles++;if(dut.failed||cycles>3500000)$fatal(1,"wrapper diagnostic failure");end
  if(dut.observed_state!==EXPECTED||dut.total_samples!=990)$fatal(1,"wrapper signature");
  while(!captured)begin @(negedge clock);if(dut.failed)$fatal(1,"late diagnostic failure");end
  menu_reset(1);repeat(5)@(negedge clock);if(!dut.core_reset||led)$fatal(1,"menu reset did not clear PASS");
  menu_reset(0);repeat(5)@(negedge clock);if(dut.core_reset||led)$fatal(1,"menu release");
  $display("actual pinned HPS wrapper PASS: %d clocks, %d interface checks, %d active pixels; menu reset accepted",cycles,checks,active);$finish;
 end
endmodule
