// Force-blank/VBlank OAM access with physical low/high table aliasing.
// Conservative subset: OBSEL=0 (8x8 small objects, base 0), no rotation.
module snes_oam_ports(
 input logic clk,reset,valid,write,input logic [23:0] address,input logic [7:0] wdata,
 input logic forced_blank,vblank,output logic selected,ready,rejected,output logic [7:0] rdata,
 output logic oam_valid,oam_write,output logic [9:0] oam_address,output logic [1:0] oam_lanes,
 output logic [15:0] oam_wdata,input logic oam_ready,input logic [7:0] oam_rdata,
 input logic restore_valid,input logic [39:0] restore_state,output logic restore_accepted,output logic [39:0] checkpoint);
 logic [8:0] saved_address;
 logic [9:0] pointer;
 logic [7:0] low_latch;
 logic previous_blank,previous_vblank;
 wire [15:0] regaddr=address[15:0];
 wire safe_access=forced_blank||vblank;
 assign checkpoint={11'b0,previous_blank,previous_vblank,saved_address,pointer,low_latch};
 assign restore_accepted=restore_valid&&!valid&&!reset&&restore_state[39:29]==0;
 always_comb begin
  selected=0;ready=0;rejected=0;rdata=0;oam_valid=0;oam_write=0;oam_lanes=0;oam_wdata=0;
  oam_address=pointer[9]?{5'b10000,pointer[4:0]}:pointer;
  if(!address[22])case(regaddr)
   16'h2101,16'h2102,16'h2103,16'h2104,16'h2138:selected=1;
   default:;
  endcase
  if(valid&&selected&&!reset)begin
   if(!safe_access)rejected=1;
   else if(write)case(regaddr)
    16'h2101:begin ready=wdata==0;rejected=!ready;end
    16'h2102:ready=1;
    16'h2103:begin ready=!wdata[7];rejected=!ready;end
    16'h2104:begin
     if(pointer[9])begin oam_valid=1;oam_write=1;oam_lanes=pointer[0]?2'b10:2'b01;oam_wdata={2{wdata}};ready=oam_ready;end
     else if(pointer[0])begin oam_valid=1;oam_write=1;oam_lanes=2'b11;oam_wdata={wdata,low_latch};ready=oam_ready;end
     else ready=1;
    end
    default:rejected=1;
   endcase
   else if(regaddr==16'h2138)begin oam_valid=1;ready=oam_ready;rdata=oam_rdata;end
   else rejected=1;
  end
 end
 always_ff @(posedge clk)begin
  if(reset)begin saved_address<=0;pointer<=0;low_latch<=0;previous_blank<=1;previous_vblank<=0;end
  else if(restore_accepted){previous_blank,previous_vblank,saved_address,pointer,low_latch}<=restore_state[28:0];
  else begin
   previous_blank<=forced_blank;previous_vblank<=vblank;
   if((vblank&&!previous_vblank&&!forced_blank)||(previous_blank&&!forced_blank&&vblank))pointer<={saved_address,1'b0};
   if(valid&&selected&&ready)begin
    if(write)case(regaddr)
     16'h2102:begin saved_address[7:0]<=wdata;pointer<={saved_address[8],wdata,1'b0};end
     16'h2103:begin saved_address[8]<=wdata[0];pointer<={wdata[0],saved_address[7:0],1'b0};end
     16'h2104:begin if(!pointer[9]&&!pointer[0])low_latch<=wdata;pointer<=pointer+1'b1;end
     default:;
    endcase
    else pointer<=pointer+1'b1;
   end
  end
 end
endmodule
