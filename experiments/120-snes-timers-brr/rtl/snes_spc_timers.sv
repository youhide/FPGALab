// Three SPC timers; continuously running nominal divider, gated stages,
// compare-after-increment, 4-bit read-clear output and rising-enable reset.
module snes_spc_timers(input logic clk,reset,apu_tick,valid,write,input logic [3:0] address,input logic [7:0] wdata,
 output logic ready,rejected,output logic [7:0] rdata,input logic restore_valid,input logic [95:0] restore_state,
 output logic restore_accepted,output logic [95:0] checkpoint);
 logic [6:0] divider;logic [2:0] enabled;
 logic [7:0] target[0:2],stage[0:2];logic [3:0] count[0:2];
 assign checkpoint[95:60]={26'b0,divider,enabled};
 for(genvar i=0;i<3;i++)assign checkpoint[i*20+:20]={target[i],stage[i],count[i]};
 assign restore_accepted=restore_valid&&!valid&&!reset&&restore_state[95:70]==0;
 always_comb begin
  ready=0;rejected=0;rdata=0;
  if(valid&&!reset)begin
   if(write)begin
    if(address==1)ready=(wdata&8'hc8)==0;
    else if(address>=10&&address<=12)ready=1;
   end else begin
    if(address==1||address>=10)ready=1;
    if(address>=13)rdata={4'b0,count[address-13]};
   end
   rejected=!ready;
  end
 end
 integer j;
 always_ff @(posedge clk)begin
  if(reset)begin divider<=0;enabled<=0;for(j=0;j<3;j++)begin target[j]<=0;stage[j]<=0;count[j]<=0;end end
  else if(restore_accepted)begin {divider,enabled}<=restore_state[69:60];
   for(j=0;j<3;j++){target[j],stage[j],count[j]}<=restore_state[j*20+:20];
  end else begin
   if(apu_tick)begin
    divider<=divider+1'b1;
    for(j=0;j<3;j++)if(enabled[j]&&(j==2?divider[3:0]==15:divider==127))begin
     if(8'(stage[j]+1'b1)==target[j])begin stage[j]<=0;count[j]<=count[j]+1'b1;end
     else stage[j]<=stage[j]+1'b1;
    end
   end
   if(valid&&ready)begin
    if(write&&address==1)begin
     for(j=0;j<3;j++)if(wdata[j]&&!enabled[j])begin stage[j]<=0;count[j]<=0;end
     enabled<=wdata[2:0];
    end else if(write&&address>=10&&address<=12)target[address-10]<=wdata;
    else if(!write&&address>=13)count[address-13]<=0;
   end
  end
 end
endmodule
