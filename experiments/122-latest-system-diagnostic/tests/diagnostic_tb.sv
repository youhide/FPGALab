module diagnostic_tb;
 logic clk=0,reset=1;always #5 clk=!clk;
 wire passed,failed;wire [31:0] pcm_hash,state_hash,physical_checks,virtual_ticks;
 wire [15:0] boot_slices,nonzero_samples,total_samples;
 snes_latest_diagnostic dut(.*);
 integer cycles,baseline_cycles;logic [31:0] baseline_hash,baseline_ticks;logic [15:0] baseline_samples;
 task tick;begin @(posedge clk);#1;end endtask
 initial begin
  for(integer run=0;run<2;run++)begin
   @(negedge clk);reset=1;repeat(4)tick();@(negedge clk);reset=0;cycles=0;
   while(!passed&&!failed)begin tick();cycles++;if(cycles>5000000)$fatal(1,"autonomous timeout phase %d",dut.phase);end
   if(!passed||failed||state_hash!==32'hd5d7056a)$fatal(1,"diagnostic failed phase=%d audio=%h nonzero=%d words=%d slices=%d",dut.phase,pcm_hash,nonzero_samples,physical_checks,boot_slices);
   if(run==0)begin baseline_cycles=cycles;baseline_hash=state_hash;baseline_ticks=virtual_ticks;baseline_samples=total_samples;end
   else if(cycles!=baseline_cycles||state_hash!=baseline_hash||virtual_ticks!=baseline_ticks||total_samples!=baseline_samples)$fatal(1,"reset repeat mismatch");
   $display("autonomous run %d: cycles=%d state=%h PCM=%h nonzero=%d total=%d words=%d virtual ticks=%d boot=%d",run,cycles,state_hash,pcm_hash,nonzero_samples,total_samples,physical_checks,virtual_ticks,boot_slices);
  end
  $finish;
 end
endmodule
