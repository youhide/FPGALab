module bad_oracle_tb;
 logic clk=0,reset=1;always #5 clk=!clk;
 wire passed,failed;wire [31:0] pcm_hash,state_hash,physical_checks,virtual_ticks;
 wire [15:0] boot_slices,nonzero_samples,total_samples;
 snes_latest_diagnostic #(.EXPECTED_PCM_HASH(32'hff063662)) dut(.*);
 integer cycles=0;
 task tick;begin @(posedge clk);#1;end endtask
 initial begin
  repeat(4)tick();@(negedge clk);reset=0;
  while(!passed&&!failed)begin tick();cycles++;if(cycles>5000000)$fatal(1,"bad oracle timeout");end
  if(passed||!failed||pcm_hash!==32'hff063663||state_hash!==32'hd5d7056a||nonzero_samples!=66||physical_checks!=131648)
    $fatal(1,"bad oracle test failed before independent comparison or accepted incorrect signature");
  $display("bad independent PCM signature rejected after complete diagnostic (%d cycles)",cycles);$finish;
 end
endmodule
