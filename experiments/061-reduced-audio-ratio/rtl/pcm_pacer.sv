// Reduce the phase accumulator by the rate ratio's greatest common
// divisor. Identical sample epochs, smaller arithmetic/register width.
module pcm_pacer #(
    parameter integer CLOCK_HZ=50000000,
    parameter integer SAMPLE_HZ=48000
)(
    input wire clk,reset,
    input wire sample_valid,input wire signed [15:0] sample,
    output wire sample_ready,output reg signed [15:0] pcm
);
    function automatic integer gcd(input integer a,b);
        integer t;
        begin
            while(b!=0)begin t=a%b;a=b;b=t;end
            gcd=a;
        end
    endfunction
    localparam integer VALID_RATE=CLOCK_HZ>0&&SAMPLE_HZ>0&&SAMPLE_HZ<=CLOCK_HZ;
    localparam integer DIVISOR=VALID_RATE?gcd(CLOCK_HZ,SAMPLE_HZ):1;
    generate if(!VALID_RATE)begin: invalid_rate
        initial $fatal(1,"PCM rates must satisfy 0 < sample <= clock");
    end endgenerate
    localparam integer RATIO=VALID_RATE?CLOCK_HZ/DIVISOR:1;
    localparam integer PHASE_BITS=RATIO>1?$clog2(RATIO):1;
    localparam [PHASE_BITS-1:0] STEP=PHASE_BITS'(SAMPLE_HZ/DIVISOR);
    localparam [PHASE_BITS-1:0] LIMIT=PHASE_BITS'(RATIO-SAMPLE_HZ/DIVISOR);
    reg[PHASE_BITS-1:0] phase;
    assign sample_ready=!reset&&(phase>=LIMIT);
    always @(posedge clk)begin
        if(reset)begin phase<=0;pcm<=0;end
        else if(sample_ready)begin phase<=phase-LIMIT;pcm<=sample_valid?sample:16'sd0;end
        else phase<=phase+STEP;
    end
endmodule
