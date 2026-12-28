// Retained voice-0 configuration only. No KON/KOFF, interpolation,
// envelope, mixer, noise or echo processing in this module.
module snes_dsp_config(input logic clk,reset,valid,write,data_port,input logic [7:0] wdata,
 output logic ready,rejected,output logic [7:0] rdata,input logic restore_valid,input logic [127:0] restore_state,
 output logic restore_accepted,output logic [127:0] checkpoint);
 logic [7:0] selected_address,regfile[0:11];logic [3:0] idx;logic known;
 assign checkpoint[127:96]={24'b0,selected_address};
 for(genvar i=0;i<12;i++)assign checkpoint[i*8+:8]=regfile[i];
 assign restore_accepted=restore_valid&&!valid&&!reset&&restore_state[127:104]==0;
 always_comb begin
  known=1;idx=0;
  if(selected_address[6:0]<8)idx={1'b0,selected_address[2:0]};
  else case(selected_address[6:0])
   7'h0c:idx=8;7'h1c:idx=9;7'h5d:idx=10;7'h6c:idx=11;
   default:known=0;
  endcase
  ready=0;rejected=0;rdata=selected_address;
  if(valid&&!reset)begin
   if(!data_port)ready=1;
   else if(known)begin
    rdata=regfile[idx];ready=!write||selected_address[7]||idx!=11||((wdata&8'h60)==8'h60);
   end
   rejected=!ready;
  end
 end
 integer i;
 always_ff @(posedge clk)begin
  if(reset)begin selected_address<=0;for(i=0;i<12;i++)regfile[i]<=i==11?8'he0:0;end
  else if(restore_accepted)begin selected_address<=restore_state[103:96];for(i=0;i<12;i++)regfile[i]<=restore_state[i*8+:8];end
  else if(valid&&ready&&write)begin
   if(!data_port)selected_address<=wdata;
   else if(!selected_address[7])regfile[idx]<=wdata;
  end
 end
endmodule
