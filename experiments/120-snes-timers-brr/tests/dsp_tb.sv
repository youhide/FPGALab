module dsp_tb;
 logic clk=0,reset=1,valid=0,write=0,data_port=0,restore_valid=0;always #5 clk=!clk;
 logic [7:0] wdata=0;logic [127:0] restore_state=0;wire ready,rejected,restore_accepted;wire [7:0] rdata;wire [127:0] checkpoint;
 snes_dsp_config dut(.*);logic [127:0] saved;
 task tick;begin @(posedge clk);#1;end endtask
 task access(input logic wr,dp,input [7:0] v,input logic accept);
 begin @(negedge clk);valid=1;write=wr;data_port=dp;wdata=v;#1;
 if(ready!==accept||rejected===accept||(!wr&&accept&&rdata!==v))$fatal(1,"DSP access got %h want %h",rdata,v);
 tick();@(negedge clk);valid=0;end endtask
 initial begin
  repeat(2)tick();@(negedge clk);reset=0;
  access(1,0,0,1);access(1,1,'h44,1);access(1,0,'h80,1);access(1,1,'h77,1);access(0,1,'h44,1);access(0,0,'h80,1);
  access(1,0,'h6c,1);access(0,1,'he0,1);access(1,1,'h60,1);saved=checkpoint;
  access(1,1,0,0);if(checkpoint!==saved)$fatal(1,"unmute modified config");
  access(1,0,'h4c,1);access(1,1,1,0);
  @(negedge clk);restore_valid=1;restore_state=saved;#1;if(!restore_accepted)$fatal(1,"DSP restore");tick();@(negedge clk);restore_valid=0;
  if(checkpoint!==saved)$fatal(1,"DSP checkpoint");
  $display("DSP mirrored register read, high-bit write inhibit, muted configuration, dynamic KON refusal and checkpoint restore verified");$finish;
 end
endmodule
