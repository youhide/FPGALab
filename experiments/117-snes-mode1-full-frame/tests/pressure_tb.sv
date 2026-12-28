module pressure_tb;
 logic clk=0,reset=1,start=0;always #5 clk=!clk;
 logic [23:0] bg_map=0;logic [11:0] bg_tile=0;logic [29:0] scroll_x=0,scroll_y=0;logic [7:0] bg_mode=1;
 logic [3:0] main_enable=8;logic forced_blank=0;logic [3:0] brightness=15;
 wire busy,done,rejected,pixel_valid;wire [7:0] pixel_x,pixel_y;wire [14:0] pixel;wire [15:0] read_address;
 logic [31:0] read_data;integer count=0;logic large_obj=0;logic [7:0] obj_y=0;
 snes_mode1_frame dut(.*);
 always_comb begin
  read_data=0;
  if(read_address>=16'hc080&&read_address<16'hc100)
    read_data=read_address-16'hc080<count?{16'b0,obj_y,8'b0}:32'h0000e000;
  if(read_address>=16'hc100&&read_address<16'hc108&&large_obj)read_data=32'haaaaaaaa;
 end
 task tick;begin @(posedge clk);#1;end endtask
 task run(input integer n,input logic lg,input logic expect_fail);
 begin
  @(negedge clk);reset=1;count=n;large_obj=lg;tick();@(negedge clk);reset=0;start=1;tick();@(negedge clk);start=0;
  for(integer i=0;i<1000;i++)begin
   tick();
   if(done||pixel_valid)begin
    if(expect_fail&&(!done||!rejected||pixel_valid))$fatal(1,"pressure accepted");
    if(!expect_fail&&(!pixel_valid||rejected))$fatal(1,"legal pressure refused");
    i=1000;
   end else if(i==999)$fatal(1,"pressure timeout");
  end
 end endtask
 initial begin
  run(32,0,0);run(33,0,1);run(17,1,0);run(18,1,1);
  // Later-line rejection: 256 candidate pixels may have streamed, but
  // no success terminal event exists; the staging consumer must discard.
  @(negedge clk);reset=1;count=33;large_obj=0;obj_y=1;tick();@(negedge clk);reset=0;start=1;tick();@(negedge clk);start=0;
  begin : late
   integer candidate_pixels;
   candidate_pixels=0;
   for(integer i=0;i<2000;i++)begin tick();if(pixel_valid)candidate_pixels++;
    if(done)begin if(!rejected||candidate_pixels!=256)$fatal(1,"late pressure failure %d",candidate_pixels);disable late;end
   end
   $fatal(1,"late pressure timeout");
  end
  $display("Conservative whole-frame pressure admission: 32 objects and 34 tiles accepted; 33 objects or 36 tiles refused on overloaded line; late candidate discarded by completion contract");$finish;
 end
endmodule
