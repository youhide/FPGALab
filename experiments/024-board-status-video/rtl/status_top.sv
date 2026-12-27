// Board-facing logical signals; the actual platform's top-level pin/clock
// assignments and scaler interface are deliberately not part of this design.
module status_top #(
    parameter integer CORRUPT_INDEX=-1,
    parameter integer STALL_INDEX=-1
)(
    input logic clk,reset,
    output wire ce_pixel,active_video,hsync,vsync,
    output wire[23:0] rgb,
    output wire[9:0] x,y,
    output wire finished,passed,failed
);
    wire[15:0] checked,restores,rejections;
    wire[7:0] failure_index;
    wire[2:0] failure_code;
    wire[127:0] observed,expected;
    board_selftest #(.CORRUPT_INDEX(CORRUPT_INDEX),.STALL_INDEX(STALL_INDEX)) diagnostic(
        clk,reset,finished,passed,failed,checked,restores,rejections,failure_index,failure_code,observed,expected);
    status_video video(clk,reset,finished,passed,failed,checked,restores,rejections,
        failure_index,failure_code,observed,expected,ce_pixel,active_video,hsync,vsync,rgb,x,y);
endmodule
