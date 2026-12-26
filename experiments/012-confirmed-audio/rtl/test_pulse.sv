// Non-musical instrument test signal, not a console APU or music sequencer.
// A finite, falling-amplitude bipolar pulse per accepted confirmed event.
module test_pulse(
    input logic clk,reset,
    input logic event_valid,event_kind,
    input logic[31:0] event_frame,
    output wire event_ready,
    output wire sample_valid,
    input logic sample_ready,
    output logic signed[15:0] sample,
    output logic[31:0] sample_frame,
    output logic sample_kind,
    output logic[6:0] sample_index
);
    logic active;
    logic signed[15:0] amplitude;
    wire negative=sample_kind?sample_index[3]:sample_index[2];
    assign event_ready=!active&&!reset;
    assign sample_valid=active&&!reset;
    always @* begin
        amplitude=16'sd4096-$signed({9'd0,sample_index})*16'sd32;
        sample=negative?-amplitude:amplitude;
    end
    always @(posedge clk)begin
        if(reset)begin active<=0;sample_kind<=0;sample_frame<=0;sample_index<=0;end
        else if(!active&&event_valid)begin
            active<=1;sample_kind<=event_kind;sample_frame<=event_frame;sample_index<=0;
        end else if(active&&sample_ready)begin
            if(sample_index==127)active<=0;
            else sample_index<=sample_index+1'b1;
        end
    end
endmodule
