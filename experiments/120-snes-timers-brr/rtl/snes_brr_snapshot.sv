// Bounded raw BRR decoder from an immutable confirmed ARAM image and
// retained voice-0 directory/source configuration. Not a live DSP voice.
module snes_brr_snapshot(input logic clk,reset,start,input logic [7:0] dir_page,srcn,input logic [15:0] max_samples,
 output logic busy,done,rejected,truncated,end_seen,sample_valid,output logic signed [15:0] pcm,
 output logic [15:0] read_address,input logic [7:0] read_data);
 localparam IDLE=0,DIR0=1,DIR1=2,DIR2=3,DIR3=4,HEADER=5,BYTE_READ=6,HI=7,LO=8;
 logic [3:0] state,index;
 logic [15:0] directory,pointer,loop_pointer,count,limit;
 logic [7:0] header,held;
 logic signed [14:0] old_sample,older_sample,decoded;
 wire signed [3:0] nibble=state==HI?held[7:4]:held[3:0];
 snes_brr_sample sample_decoder(nibble,header[7:4],header[3:2],old_sample,older_sample,decoded,pcm);
 assign busy=state!=IDLE;assign sample_valid=state==HI||state==LO;
 always_comb begin
  read_address=pointer;
  case(state)
   DIR0:read_address=directory;DIR1:read_address=directory+1'b1;DIR2:read_address=directory+16'd2;DIR3:read_address=directory+16'd3;
   BYTE_READ:read_address=pointer+16'd1+{13'b0,index[3:1]};
   default:;
  endcase
 end
 always_ff @(posedge clk)begin
  if(reset)begin state<=IDLE;index<=0;directory<=0;pointer<=0;loop_pointer<=0;count<=0;limit<=0;header<=0;held<=0;
   old_sample<=0;older_sample<=0;done<=0;rejected<=0;truncated<=0;end_seen<=0;end
  else begin
   done<=0;rejected<=0;
   case(state)
    IDLE:if(start)begin
     truncated<=0;end_seen<=0;count<=0;old_sample<=0;older_sample<=0;
     if(max_samples==0)begin done<=1;rejected<=1;end
     else begin directory<={dir_page,8'b0}+{6'b0,srcn,2'b0};limit<=max_samples;state<=DIR0;end
    end
    DIR0:begin pointer[7:0]<=read_data;state<=DIR1;end
    DIR1:begin pointer[15:8]<=read_data;state<=DIR2;end
    DIR2:begin loop_pointer[7:0]<=read_data;state<=DIR3;end
    DIR3:begin loop_pointer[15:8]<=read_data;state<=HEADER;end
    HEADER:begin header<=read_data;index<=0;state<=BYTE_READ;end
    BYTE_READ:begin held<=read_data;state<=HI;end
    HI,LO:begin
     older_sample<=old_sample;old_sample<=decoded;count<=count+1'b1;index<=index+1'b1;
     if(index==15&&header[0])end_seen<=1;
     if(index==15&&header[0]&&!header[1])begin state<=IDLE;done<=1;end
     else if(count+1'b1==limit)begin state<=IDLE;done<=1;truncated<=1;end
     else if(index==15)begin pointer<=header[0]&&header[1]?loop_pointer:pointer+16'd9;state<=HEADER;end
     else state<=HI==state?LO:BYTE_READ;
    end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
