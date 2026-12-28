module timers_tb;
 logic clk=0,reset=1,apu_tick=0,valid=0,write=0,restore_valid=0;always #5 clk=!clk;
 logic [3:0] address=0;logic [7:0] wdata=0;logic [95:0] restore_state=0;
 wire ready,rejected,restore_accepted;wire [7:0] rdata;wire [95:0] checkpoint;
 snes_spc_timers dut(.*);logic [95:0] mid,final_state;
 task tick;begin @(posedge clk);#1;end endtask
 task ticks(input integer n);begin @(negedge clk);apu_tick=1;repeat(n)tick();@(negedge clk);apu_tick=0;end endtask
 task put(input [3:0] addr,input [7:0] value);begin @(negedge clk);valid=1;write=1;address=addr;wdata=value;#1;if(!ready||rejected)$fatal(1,"timer write");tick();@(negedge clk);valid=0;end endtask
 task get(input [3:0] addr,input [7:0] want);begin @(negedge clk);valid=1;write=0;address=addr;#1;if(!ready||rejected||rdata!==want)$fatal(1,"timer %h got %h want %h",addr,rdata,want);tick();@(negedge clk);valid=0;end endtask
 initial begin
  repeat(2)tick();@(negedge clk);reset=0;
  // Free-running divider while disabled, rising enable does not reset it.
  ticks(127);put(10,1);put(11,2);put(12,1);put(1,7);ticks(1);
  get(13,1);get(14,0);get(15,1);get(15,0);
  ticks(128);get(14,1);get(13,1);get(15,8);
  // Zero target means 256 prescaled ticks, not disabled.
  put(1,0);put(12,0);put(1,4);ticks(2048);mid=checkpoint;
  ticks(2047);get(15,0);ticks(1);get(15,1);final_state=checkpoint;
  @(negedge clk);restore_valid=1;restore_state=mid;#1;if(!restore_accepted)$fatal(1,"timer restore");tick();@(negedge clk);restore_valid=0;
  ticks(2048);get(15,1);if(checkpoint!==final_state)$fatal(1,"timer replay");
  // Counter wraps at sixteen and repeated enable does not reset.
  put(1,0);put(12,1);put(1,4);ticks(16);put(1,4);get(15,1);ticks(16*16);get(15,0);
  put(1,0);ticks(47);get(15,0);
  $display("SPC timers 128/16 dividers, free phase, target zero, read-clear, repeated enable, wrap and mid-count restore verified");$finish;
 end
endmodule
