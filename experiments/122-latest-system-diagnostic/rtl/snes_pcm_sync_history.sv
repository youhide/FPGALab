// Frame-tagged stereo PCM staging. Speculative writes can be discarded;
// only complete frames strictly before the retained floor are emitted.
module snes_pcm_sync_history(input logic clk,reset,frame_open,input logic [31:0] frame,retained_floor,
 input logic admin_done,input logic [2:0] admin_op,output logic begin_ready,
 input logic input_valid,input logic signed [15:0] input_left,input_right,
 output logic output_valid,input logic output_ready,output logic signed [15:0] output_left,output_right,
 output logic [31:0] output_frame,output logic fault,drained);
 localparam MAX=1024;
 logic [7:0] occupied,complete;
 logic [31:0] tags[0:7],next_emit;
 logic [10:0] counts[0:7],emit_index;
 logic [31:0] samples[0:8191],read_sample;logic read_pending;
 wire [2:0] slot=frame[2:0],emit_slot=next_emit[2:0];
 wire eligible=next_emit!=retained_floor&&occupied[emit_slot]&&complete[emit_slot]&&tags[emit_slot]==next_emit;
 assign begin_ready=!occupied[slot]||tags[slot]==frame;
 assign output_valid=read_pending;
 assign drained=next_emit==retained_floor&&!read_pending;
 assign output_frame=next_emit;
 assign {output_left,output_right}=read_sample;
 integer i;
 always_ff @(posedge clk)begin
  if(reset)begin occupied<=0;complete<=0;next_emit<=0;emit_index<=0;read_pending<=0;read_sample<=0;fault<=0;for(i=0;i<8;i++)begin tags[i]<=0;counts[i]<=0;end end
  else begin
   if(admin_done)case(admin_op)
    0:begin if(!begin_ready)fault<=1;else begin occupied[slot]<=1;complete[slot]<=0;tags[slot]<=frame;counts[slot]<=0;end end
    2:complete[3'(frame-1'b1)]<=1;
    3,4:for(i=0;i<8;i++)if(occupied[i]&&(tags[i]-frame)<8)begin occupied[i]<=0;complete[i]<=0;counts[i]<=0;end
    default:;
   endcase
   if(input_valid)begin
    if(!frame_open||!occupied[slot]||tags[slot]!=frame||complete[slot]||counts[slot]>=MAX)fault<=1;
    else begin samples[{slot,counts[slot][9:0]}]<={input_left,input_right};counts[slot]<=counts[slot]+1'b1;end
   end
   if(read_pending)begin
    if(output_ready)begin read_pending<=0;emit_index<=emit_index+1'b1;end
   end else if(eligible)begin
    if(emit_index==counts[emit_slot])begin occupied[emit_slot]<=0;complete[emit_slot]<=0;emit_index<=0;next_emit<=next_emit+1'b1;end
    else begin read_sample<=samples[{emit_slot,emit_index[9:0]}];read_pending<=1;end
   end
  end
 end
endmodule
