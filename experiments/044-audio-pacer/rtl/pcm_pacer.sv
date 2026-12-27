// Single-clock fractional sample enable. No synthesized audio clock.
// Consume one PCM word per nominal output sample and hold an explicit
// silent value at sample boundaries where no confirmed sample is available.
module pcm_pacer #(
    parameter integer CLOCK_HZ=50000000,
    parameter integer SAMPLE_HZ=48000,
    parameter integer PHASE_BITS=$clog2(CLOCK_HZ)
)(
    input wire clk,reset,
    input wire sample_valid,input wire signed [15:0] sample,
    output wire sample_ready,output reg signed [15:0] pcm
);
    reg[PHASE_BITS-1:0] phase;
    localparam [PHASE_BITS-1:0] STEP=PHASE_BITS'(SAMPLE_HZ);
    localparam [PHASE_BITS-1:0] LIMIT=PHASE_BITS'(CLOCK_HZ-SAMPLE_HZ);
    assign sample_ready=!reset&&(phase>=LIMIT);
    always @(posedge clk)begin
        if(reset)begin phase<=0;pcm<=0;end
        else if(sample_ready)begin
            phase<=phase-LIMIT;
            pcm<=sample_valid?sample:16'sd0;
        end else phase<=phase+STEP;
    end
endmodule
