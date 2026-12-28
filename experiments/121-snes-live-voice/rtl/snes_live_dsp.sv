// Bounded live S-DSP voice-0: nominal 32-APU-tick sample cadence,
// pitch $1000 fixed phase, direct GAIN, signed voice/master volumes.
// Directory/BRR reads share retained ARAM. No ADSR, echo, noise, PMON,
// arbitrary pitch, multiple voices or physical microcycle timing.
module snes_live_dsp(input logic clk,reset,apu_tick,valid,write,data_port,input logic [7:0] wdata,
 output logic ready,rejected,output logic [7:0] rdata,output logic busy,ram_valid,output logic [15:0] ram_address,
 input logic ram_ready,input logic [7:0] ram_rdata,output logic pcm_valid,
 output logic signed [15:0] pcm_left,pcm_right,
 input logic restore_valid,input logic [383:0] restore_state,output logic restore_accepted,output logic [383:0] checkpoint);
 localparam WAIT=0,DIR0=1,DIR1=2,DIR2=3,DIR3=4,HEADER=5,DATA=6,DECODE=7;
 logic [3:0] state;
 logic [7:0] selected_address,regfile[0:11];logic [3:0] idx;logic known;
 logic [4:0] divider;
 logic active,key_pending;logic [2:0] delay;
 logic [15:0] pointer,loop_pointer,directory;
 logic [7:0] header,held;logic [3:0] index;
 logic signed [14:0] latest,previous,oldest,decoded;
 logic end_seen,header_needed;logic [7:0] envx,outx;
 wire signed [15:0] raw_pcm;
 wire signed [3:0] nibble=index[0]?held[3:0]:held[7:4];
 snes_brr_sample decoder(nibble,header[7:4],header[3:2],latest,previous,decoded,raw_pcm);
 wire [13:0] pitch={regfile[3][5:0],regfile[2]};
 wire admitted=pitch==14'h1000&&!regfile[5][7]&&!regfile[7][7]&&regfile[11]==8'h20&&!active&&!key_pending;
 wire [7:0] gain=regfile[7];
 logic signed [31:0] g0,g1,g2,gsum,gauss,voice,vleft,vright,left_mixed,right_mixed;
 logic signed [15:0] gauss16;
 function automatic signed [15:0] saturate(input logic signed [31:0] v);
  saturate=v>32767?16'sh7fff:v< -32768?16'sh8000:v[15:0];
 endfunction
 always_comb begin
  // Measured phase-zero Gaussian coefficients: 370, 1305, 374, 0.
  g0=($signed(oldest)*32'sd370)>>>10;
  g1=($signed(previous)*32'sd1305)>>>10;
  g2=($signed(latest)*32'sd374)>>>10;
  gsum=g0+g1+g2;
  gauss16=saturate($signed(gsum[15:0]));gauss16[0]=0;gauss={{16{gauss16[15]}},gauss16};
  voice=(gauss*$signed({1'b0,gain[6:0],4'b0}))>>>11;voice=voice&32'hfffffffe;
  vleft=(voice*$signed(regfile[0]))>>>7;vright=(voice*$signed(regfile[1]))>>>7;
  left_mixed=(vleft*$signed(regfile[8]))>>>7;right_mixed=(vright*$signed(regfile[9]))>>>7;
 end
 assign checkpoint[127:96]={24'b0,selected_address};
 for(genvar i=0;i<12;i++)assign checkpoint[i*8+:8]=regfile[i];
 assign checkpoint[383:128]={111'b0,directory,state,header_needed,outx,envx,end_seen,oldest,previous,latest,held,index,header,loop_pointer,pointer,delay,key_pending,active,divider};
 assign restore_accepted=restore_valid&&!busy&&!valid&&!reset&&restore_state[383:273]==0&&restore_state[256:253]==0&&restore_state[127:104]==0;
 assign busy=state!=WAIT;
 assign ram_valid=state==DIR0||state==DIR1||state==DIR2||state==DIR3||state==HEADER||state==DATA;
 always_comb begin
  ram_address=pointer;
  case(state)
   DIR0:ram_address=directory;DIR1:ram_address=directory+1'b1;DIR2:ram_address=directory+16'd2;DIR3:ram_address=directory+16'd3;
   DATA:ram_address=pointer+16'd1+{13'b0,index[3:1]};
   default:;
  endcase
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
    rdata=regfile[idx];
    ready=!write||selected_address[7]||(!active&&!key_pending&&(idx!=11||(wdata&8'h3f)==8'h20));
   end else if(!write&&selected_address[6:0]==7'h08)begin ready=1;rdata=envx;end
   else if(!write&&selected_address[6:0]==7'h09)begin ready=1;rdata=outx;end
   else if(selected_address[6:0]==7'h7c)begin ready=1;rdata={7'b0,end_seen};end
   else if(write&&selected_address==8'h4c)ready=wdata==0||(wdata==1&&admitted);
   else if(write&&selected_address==8'h5c)ready=wdata==0;
   rejected=!ready;
  end
 end
 integer i;
 task automatic silent;begin pcm_valid<=1;pcm_left<=0;pcm_right<=0;end endtask
 always_ff @(posedge clk)begin
  if(reset)begin
   selected_address<=0;for(i=0;i<12;i++)regfile[i]<=i==11?8'he0:0;
   state<=WAIT;divider<=0;active<=0;key_pending<=0;delay<=0;pointer<=0;loop_pointer<=0;directory<=0;
   header<=0;index<=0;held<=0;latest<=0;previous<=0;oldest<=0;end_seen<=0;header_needed<=0;envx<=0;outx<=0;
   pcm_valid<=0;pcm_left<=0;pcm_right<=0;
  end else if(restore_accepted)begin
   selected_address<=restore_state[103:96];for(i=0;i<12;i++)regfile[i]<=restore_state[i*8+:8];
   {directory,state,header_needed,outx,envx,end_seen,oldest,previous,latest,held,index,header,loop_pointer,pointer,delay,key_pending,active,divider}<=restore_state[272:128];
   pcm_valid<=0;pcm_left<=0;pcm_right<=0;
  end else begin
   pcm_valid<=0;
   if(valid&&ready&&write)begin
    if(!data_port)selected_address<=wdata;
    else if(!selected_address[7])begin
     if(known)regfile[idx]<=wdata;
     else if(selected_address==8'h4c&&wdata==1)key_pending<=1;
     else if(selected_address==8'h7c)end_seen<=0;
    end
   end
   if(apu_tick)divider<=divider+1'b1;
   case(state)
    WAIT:if(apu_tick&&divider==31)begin
     if(key_pending)begin
      active<=1;key_pending<=0;delay<=5;header_needed<=1;index<=0;end_seen<=0;envx<=0;outx<=0;
      latest<=0;previous<=0;oldest<=0;directory<={regfile[10],8'b0}+{6'b0,regfile[4],2'b0};state<=DIR0;silent();
     end else if(!active)begin envx<=0;outx<=0;silent();end
     else if(delay!=0)begin delay<=delay-1'b1;silent();end
     else if(header_needed)state<=HEADER;
     else if(!index[0])state<=DATA;else state<=DECODE;
    end
    DIR0:if(ram_ready)begin pointer[7:0]<=ram_rdata;state<=DIR1;end
    DIR1:if(ram_ready)begin pointer[15:8]<=ram_rdata;state<=DIR2;end
    DIR2:if(ram_ready)begin loop_pointer[7:0]<=ram_rdata;state<=DIR3;end
    DIR3:if(ram_ready)begin loop_pointer[15:8]<=ram_rdata;state<=WAIT;end
    HEADER:if(ram_ready)begin header<=ram_rdata;header_needed<=0;index<=0;state<=DATA;end
    DATA:if(ram_ready)begin held<=ram_rdata;state<=DECODE;end
    DECODE:begin
     latest<=decoded;previous<=latest;oldest<=previous;
     pcm_left<=saturate(left_mixed);pcm_right<=saturate(right_mixed);pcm_valid<=1;envx<=gain;outx<=voice[15:8];
     if(index==15)begin
      index<=0;header_needed<=1;
      if(header[0])begin end_seen<=1;if(header[1])pointer<=loop_pointer;else active<=0;end
      else pointer<=pointer+16'd9;
     end else index<=index+1'b1;
     state<=WAIT;
    end
    default:state<=WAIT;
   endcase
  end
 end
endmodule
