module oam_tb;
 logic clk=0,reset=1,valid=0,write=0,forced_blank=1,vblank=0,oam_ready=0,restore_valid=0;
 always #5 clk=!clk;
 logic [23:0] address=0;logic [7:0] wdata=0;logic [39:0] restore_state=0;
 wire selected,ready,rejected,oam_valid,oam_write,restore_accepted;
 wire [7:0] rdata;wire [9:0] oam_address;wire [1:0] oam_lanes;
 wire [15:0] oam_wdata;wire [39:0] checkpoint;
 logic [7:0] mem[0:543];wire [7:0] oam_rdata=mem[oam_address];
 snes_oam_ports dut(.*);
 integer writes=0;logic [39:0] mid;
 always @(posedge clk)if(oam_valid&&oam_write&&oam_ready)begin
  if(oam_lanes[0])mem[{oam_address[9:1],1'b0}]<=oam_wdata[7:0];
  if(oam_lanes[1])mem[{oam_address[9:1],1'b1}]<=oam_wdata[15:8];
  writes<=writes+1;
 end
 task tick;begin @(posedge clk);#1;end endtask
 task access(input logic wr,input [15:0] a,input [7:0] val,input logic ok);
 begin @(negedge clk);valid=1;write=wr;address={8'b0,a};wdata=val;oam_ready=1;#1;
 if(!selected||ready!==ok||rejected===ok||(!wr&&ok&&rdata!==val))$fatal(1,"port %h got %h expected %h",a,rdata,val);
 tick();@(negedge clk);valid=0;end endtask
 initial begin
  for(integer i=0;i<544;i++)mem[i]='hcc;
  repeat(2)tick();@(negedge clk);reset=0;
  access(1,'h2102,0,1);access(1,'h2103,0,1);access(1,'h2104,'h12,1);mid=checkpoint;
  if(writes||mem[0]!==8'hcc)$fatal(1,"low byte visible before odd commit");
  @(negedge clk);valid=1;write=1;address='h002104;wdata='h34;oam_ready=0;
  repeat(17)begin tick();if(checkpoint!==mid||writes||ready)$fatal(1,"stalled odd write changed state");end
  @(negedge clk);oam_ready=1;tick();@(negedge clk);valid=0;
  if(writes!=1||mem[0]!==8'h12||mem[1]!==8'h34)$fatal(1,"pair commit");
  @(negedge clk);restore_valid=1;restore_state=mid;#1;if(!restore_accepted)$fatal(1,"mid-pair restore");tick();@(negedge clk);restore_valid=0;
  access(1,'h2104,'h56,1);if(mem[0]!==8'h12||mem[1]!==8'h56)$fatal(1,"restored byte pair");
  access(1,'h2102,'hff,1);access(1,'h2103,1,1);access(1,'h2104,'h78,1);access(1,'h2104,'h9a,1);
  if(mem[542]!==8'h78||mem[543]!==8'h9a)$fatal(1,"high alias immediate writes");
  access(1,'h2104,'hbc,1);access(1,'h2104,'hde,1);if(mem[0]!==8'hbc||mem[1]!==8'hde)$fatal(1,"low wrap");
  access(1,'h2102,'h0f,1);access(1,'h2103,1,1);access(0,'h2138,'h78,1);access(0,'h2138,'h9a,1);
  access(1,'h2103,'h81,0);access(1,'h2101,1,0);
  @(negedge clk);forced_blank=0;tick();access(0,'h2138,0,0);access(1,'h2104,0,0);
  $display("OAM paired low writes, high mirror and wrap, 17-cycle stall, mid-pair restore and unsupported access refusal verified");$finish;
 end
endmodule
