// Structural synthesis top only: the autonomous diagnostic and raster,
// without the pinned HPS/scaler board framework. Never a board project.
module diagnostic_island (
    input wire clock,reset,
    output wire [23:0] rgb,
    output wire ce,de,hs,vs,pass_led,fail_led
);
    wire [15:0] commands,corrections,rejections,publications;
    wire [159:0] observed,expected;
    wire [9:0] x,y;
    probe816_board probe(clock,~reset,pass_led,fail_led,commands,corrections,
        rejections,publications,observed,expected);
    diagnostic_video video(clock,reset,reset,pass_led,fail_led,commands,
        corrections,rejections,publications,observed,expected,
        ce,de,hs,vs,rgb,x,y);
endmodule
