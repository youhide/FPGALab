module autojoy_tb;
 logic clk=0,reset=1,master_tick=0,valid=0,write=0,vblank=0,hblank=0,dot_tick=0,nmi_accepted=0,restore_valid=0;
 always #5 clk=!clk;
 logic [23:0] address=0;
 logic [7:0] wdata=0,mdr=0;
 logic [8:0] hcount=0,vcount=0;
 logic [11:0] pad1='ha5c,pad2='h731;
 logic [143:0] restore_state=0;
 wire selected,ready,rejected,nmi_pending,irq_level,restore_accepted;
 wire [7:0] rdata;
 wire [143:0] checkpoint;
 snes_autojoy_io dut(.*);
 logic [143:0] mid,done;
 task tick;begin @(posedge clk);#1;end endtask
 task access(input logic wr,input [15:0] addr,input [7:0] val,input logic accepted);
 begin @(negedge clk);valid=1;write=wr;address={8'b0,addr};wdata=val;#1;
 if(!selected||ready!==accepted||rejected===accepted||(!wr&&accepted&&rdata!==val))$fatal(1,"register %h got %h expected %h accepted %d",addr,rdata,val,accepted);
 tick();@(negedge clk);valid=0;end endtask
 task ticks(input integer n);
 begin @(negedge clk);master_tick=1;repeat(n)tick();@(negedge clk);master_tick=0;end endtask
 initial begin
  repeat(2)tick();@(negedge clk);reset=0;
  access(1,'h4200,0,1);
  @(negedge clk);vblank=1;hcount=74;vcount=225;dot_tick=1;master_tick=1;tick();
  @(negedge clk);master_tick=0;dot_tick=0;vblank=0;tick();
  if(checkpoint[77:65]!=0)$fatal(1,"disabled trigger");
  access(1,'h4200,'h81,1);
  @(negedge clk);vblank=1;hcount=74;vcount=225;dot_tick=1;master_tick=1;tick();
  @(negedge clk);master_tick=0;dot_tick=0;hcount=75;
  access(0,'h4212,'h81,1);ticks(1000);mid=checkpoint;
  access(0,'h4218,0,0);access(1,'h4016,1,0);access(0,'h4017,0,0);
  repeat(30)tick();if(checkpoint!==mid)$fatal(1,"stall changed state");
  @(negedge clk);pad1=0;pad2=0;ticks(3223);access(0,'h4212,'h81,1);ticks(1);
  access(0,'h4212,'h80,1); access(0,'h4218,'hc0,1);access(0,'h4219,'ha5,1);
  access(0,'h421a,'h10,1);access(0,'h421b,'h73,1);
  for(integer i=0;i<4;i=i+1)access(0,16'h421c+i,0,1);
  done=checkpoint;
  @(negedge clk);restore_valid=1;restore_state=mid;#1;if(!restore_accepted)$fatal(1,"restore refused");tick();
  @(negedge clk);restore_valid=0;ticks(3224);
  if(checkpoint!==done)$fatal(1,"mid-read replay mismatch");
  $display("autojoy exact 4224 modeled master ticks; disabled, early results, manual collision, stalled clock, and mid-read restore verified");$finish;
 end
endmodule
