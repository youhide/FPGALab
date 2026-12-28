module pcm_history_tb;
 logic clk=0,reset=1,frame_open=0,admin_done=0,input_valid=0,output_ready=0;
 always #5 clk=!clk;
 logic [31:0] frame=0,retained_floor=0;logic [2:0] admin_op=0;
 logic signed [15:0] input_left=0,input_right=0;
 wire begin_ready,output_valid,fault;wire signed [15:0] output_left,output_right;wire [31:0] output_frame;
 snes_pcm_history dut(.*);
 task tick;begin @(posedge clk);#1;end endtask
 task admin(input [2:0] op,input [31:0] f,input logic opened);
 begin @(negedge clk);admin_done=1;admin_op=op;frame=f;frame_open=opened;tick();@(negedge clk);admin_done=0;end endtask
 task sample(input signed [15:0] l,input signed [15:0] r);
 begin @(negedge clk);input_valid=1;input_left=l;input_right=r;tick();@(negedge clk);input_valid=0;end endtask
 initial begin
  repeat(2)tick();@(negedge clk);reset=0;
  admin(0,0,1);sample(99,98);admin(2,1,0);repeat(10)begin tick();if(output_valid)$fatal(1,"speculative output");end
  admin(3,0,0);admin(0,0,1);sample(10,-20);sample(-30,40);admin(2,1,0);
  @(negedge clk);retained_floor=1;repeat(17)begin tick();if(!output_valid||output_left!==16'sd10||output_right!==-16'sd20||output_frame!=0)$fatal(1,"stall");end
  @(negedge clk);output_ready=1;tick();if(!output_valid||output_left!==-16'sd30||output_right!==16'sd40)$fatal(1,"second sample");
  tick();repeat(4)tick();if(output_valid||fault)$fatal(1,"duplicate or fault");
  $display("PCM history speculative erase, confirm-only output, order, 17-cycle stall, exactly-once delivery verified");$finish;
 end
endmodule
