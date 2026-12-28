module apu_tb;
 logic clk=0,reset=1,clock_enable=0,valid=0,write=0;always #5 clk=!clk;
 logic [23:0] address=0;logic [7:0] wdata=0;logic frame_open=1;logic [7:0] free_pages=64;
 logic restore_valid=0;logic [255:0] restore_state=0;
 wire selected,ready,rejected,fault,aram_valid,aram_write,restore_accepted;
 wire [7:0] rdata,aram_wdata;wire [15:0] aram_address;
 logic [7:0] memory[0:65535];wire [7:0] aram_rdata=memory[aram_address];logic mem_enable=1;
 wire aram_ready=aram_valid&&mem_enable,master_tick=clock_enable&&!aram_valid;
 wire [255:0] checkpoint;
 snes_apu_engine dut(.*);
 integer ticks=0,apu_ticks=0,writes=0;logic [255:0] snap;
 always @(posedge clk)if(!reset)begin
  if(master_tick)ticks<=ticks+1;
  if(dut.apu_tick)apu_ticks<=apu_ticks+1;
  if(aram_ready&&aram_write)begin memory[aram_address]<=aram_wdata;writes<=writes+1;end
 end
 task tick;begin @(posedge clk);#1;end endtask
 task port_write(input [1:0] port,input [7:0] val);
 begin @(negedge clk);valid=1;write=1;address=24'h80217c+port;wdata=val;#1;if(!ready||!selected||rejected)$fatal(1,"CPU port");
 tick();@(negedge clk);valid=0;end endtask
 task init;
 begin @(negedge clk);reset=1;clock_enable=0;tick();@(negedge clk);reset=0;ticks=0;apu_ticks=0;writes=0;
  clock_enable=1;while(dut.phase!=2)begin tick();if(fault||ticks>6000)$fatal(1,"boot clear");end
  @(negedge clk);clock_enable=0;
  if(writes!=240||dut.apu_out[15:0]!==16'hbbaa)$fatal(1,"boot response");
 end endtask
 task begin_command(input [15:0] addr,input [7:0] tag);
 begin port_write(2,addr[7:0]);port_write(3,addr[15:8]);port_write(1,tag);port_write(0,'hcc);
  @(negedge clk);clock_enable=1;for(integer i=0;i<40;i++)tick();@(negedge clk);clock_enable=0;
 end endtask
 initial begin
  for(integer i=0;i<65536;i++)memory[i]='hcc;
  init();
  @(negedge clk);clock_enable=1;while(ticks<10000)tick();@(negedge clk);clock_enable=0;
  snap=checkpoint;repeat(19)tick();
  if(checkpoint!==snap||apu_ticks!==int'((64'(10000)*1024000)/21477272))$fatal(1,"fractional APU clock");
  for(integer i=0;i<240;i++)if(memory[i]!==0)$fatal(1,"boot RAM clear");
  @(negedge clk);restore_valid=1;restore_state=snap;restore_state[24:0]=25'd21477272;#1;
  if(restore_accepted)$fatal(1,"invalid accumulator restore");tick();@(negedge clk);restore_valid=0;
  begin_command('h00f4,1);if(dut.phase!==16)$fatal(1,"upload start");
  port_write(1,'h77);port_write(0,0);@(negedge clk);clock_enable=1;while(!fault)tick();
  if(writes!=240)$fatal(1,"I/O upload mutated RAM");
  init();begin_command('hffc0,0);if(!fault)$fatal(1,"IPL execution allowed");
  init();begin_command('h0200,1);port_write(1,1);port_write(0,0);@(negedge clk);clock_enable=1;
  while(dut.apu_out[7:0]!=0)tick();@(negedge clk);clock_enable=0;
  port_write(2,0);port_write(3,2);port_write(1,0);port_write(0,2);
  @(negedge clk);clock_enable=1;while(!fault)tick();
  if(memory['h200]!==1||writes!=241)$fatal(1,"unknown instruction mutation");
  $display("APU rational clock: 10,000 master ticks, 476 APU ticks; 240 cleared bytes, invalid restore, MMIO/IPL and unknown SPC opcode fail closed; reset restarts protocol");$finish;
 end
endmodule
