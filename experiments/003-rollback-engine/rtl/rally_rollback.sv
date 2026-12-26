// Experiment-specific glue, independent from the generic rollback scheduler.
module rally_rollback (
    input logic clk, reset,
    input logic valid,
    input logic [1:0] op, p1, p2,
    input logic [31:0] correction_frame,
    input logic correction_player,
    input logic [1:0] correction_input,
    output wire ready, done, rejected,
    output wire [127:0] published_state
);
    localparam logic [127:0] INITIAL = {24'b0, 16'b0, 16'b0, 6'b0,
        2'b11, 8'd60, 8'd80, 8'd48, 8'd48, 32'b0};
    wire [127:0] state, checkpoint;
    wire step, restore;
    wire [1:0] core_p1, core_p2;
    rollback_engine #(.STATE_BITS(128), .WINDOW_BITS(5), .RESET_CHECKPOINT(INITIAL)) controller (
        .clk(clk), .reset(reset), .valid(valid), .op(op), .p1(p1), .p2(p2),
        .correction_frame(correction_frame), .correction_player(correction_player),
        .correction_input(correction_input), .ready(ready), .done(done), .rejected(rejected),
        .published_state(published_state), .core_state(state), .core_step(step),
        .core_restore(restore), .core_p1(core_p1), .core_p2(core_p2), .core_checkpoint(checkpoint)
    );
    rally game (.clk(clk), .reset(reset), .step(step), .restore(restore),
        .p1(core_p1), .p2(core_p2), .checkpoint(checkpoint), .state(state));
endmodule
