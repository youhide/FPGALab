// BRR integer reconstruction; 15-bit history and signed-16-bit output.
// Arithmetic shifts, clamp then 15-bit wrap, no interpolation or envelope.
module snes_brr_sample(input logic signed [3:0] nibble,input logic [3:0] range_code,input logic [1:0] filter,
 input logic signed [14:0] old_sample,older_sample,output logic signed [14:0] decoded,output logic signed [15:0] pcm);
 logic signed [31:0] n,old_v,older_v,old3,old13,older3,sample_v,predicted,clamped;
 always_comb begin
  n={{28{nibble[3]}},nibble};old_v={{17{old_sample[14]}},old_sample};older_v={{17{older_sample[14]}},older_sample};
  old3=(old_v<<<1)+old_v;old13=(old_v<<<3)+(old_v<<<2)+old_v;older3=(older_v<<<1)+older_v;
  sample_v=range_code<=12?(n<<<range_code)>>>1:(n<0?-2048:0);
  case(filter)
   0:predicted=sample_v;
   1:predicted=sample_v+old_v+((-old_v)>>>4);
   2:predicted=sample_v+(old_v<<<1)+((-old3)>>>5)-older_v+(older_v>>>4);
   3:predicted=sample_v+(old_v<<<1)+((-old13)>>>6)-older_v+(older3>>>4);
  endcase
  clamped=predicted>32767?32767:predicted< -32768?-32768:predicted;
  decoded=clamped[14:0];pcm={decoded,1'b0};
 end
endmodule
