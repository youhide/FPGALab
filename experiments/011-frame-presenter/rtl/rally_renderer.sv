// Original indexed renderer. A snapshot is captured at start; future logic
// advances cannot alter the image being rendered. No physical video timing.
module rally_renderer #(parameter WIDTH=160,HEIGHT=120)(
    input logic clk,reset,start,abort,pause,
    input logic[127:0] snapshot,
    input logic[31:0] tag,
    output wire ready,
    output wire begin_valid,
    output logic[31:0] begin_tag,
    input logic begin_ready,
    output wire pixel_valid,
    output logic[7:0] pixel_data,
    input logic pixel_ready
);
    localparam IDLE=0,BEGIN=1,STREAM=2;
    logic[1:0] phase;
    logic[127:0] captured;
    logic[7:0] x,y;
    wire[7:0] left_y=captured[39:32],right_y=captured[47:40],ball_x=captured[55:48],ball_y=captured[63:56];
    assign ready=phase==IDLE&&!reset;
    assign begin_valid=phase==BEGIN&&!abort&&!reset;
    assign pixel_valid=phase==STREAM&&!pause&&!abort&&!reset;
    always @* begin
        pixel_data=0;
        if(x%16==0||y%15==0)pixel_data=1;
        if(x==0||x==WIDTH-1||y==0||y==HEIGHT-1)pixel_data=5;
        if(x==80&&y%6<3)pixel_data=5;
        if(x>=4&&x<=7&&y>=left_y&&y<left_y+8'd24)pixel_data=2;
        if(x>=152&&x<=155&&y>=right_y&&y<right_y+8'd24)pixel_data=3;
        if({1'b0,x}+1>=ball_x&&{1'b0,x}<= {1'b0,ball_x}+1 &&
           {1'b0,y}+1>=ball_y&&{1'b0,y}<= {1'b0,ball_y}+1)pixel_data=4;
    end
    always @(posedge clk)begin
        if(reset)begin phase<=IDLE;captured<=0;begin_tag<=0;x<=0;y<=0;end
        else if(abort)phase<=IDLE;
        else case(phase)
            IDLE:if(start)begin captured<=snapshot;begin_tag<=tag;x<=0;y<=0;phase<=BEGIN;end
            BEGIN:if(begin_ready)phase<=STREAM;
            STREAM:if(pixel_valid&&pixel_ready)begin
                if(x==WIDTH-1)begin
                    x<=0;if(y==HEIGHT-1)phase<=IDLE;else y<=y+1'b1;
                end else x<=x+1'b1;
            end
            default:phase<=IDLE;
        endcase
    end
endmodule
