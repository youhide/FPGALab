// Render a simple original register-driven diagnostic scene, not game art.
module console_renderer(
    input logic clk,reset,start,
    input logic[255:0] registers,
    output wire ready,begin_valid,
    output logic[31:0] begin_tag,
    input logic begin_ready,
    output wire pixel_valid,
    output logic[7:0] pixel_data,
    input logic pixel_ready
);
    localparam IDLE=0,BEGIN_FRAME=1,STREAM=2;
    logic[1:0] phase;
    logic[255:0] state;
    logic[7:0] x,y;
    wire[7:0] sx=8'd16+{1'b0,state[166:160]};
    wire[7:0] sy=8'd32+{2'b00,state[101:96]};
    // Timer and registers drive two diagnostic bars of different colors.
    wire[7:0] bar_a={1'b0,state[198:192]},bar_b={1'b0,state[166:160]};
    assign ready=phase==IDLE&&!reset;
    assign begin_valid=phase==BEGIN_FRAME&&!reset;
    assign pixel_valid=phase==STREAM&&!reset;
    always @* begin
        pixel_data=0;
        if(x%16==0||y%16==0)pixel_data=1;
        if(x==0||y==0||x==159||y==119||y==25||y==101)pixel_data=5;
        if(y>=5&&y<12&&x>=10&&x<10+bar_a)pixel_data=2;
        if(y>=15&&y<22&&x>=10&&x<10+bar_b)pixel_data=3;
        if(x>=sx-4&&x<=sx+4&&y>=sy-4&&y<=sy+4)pixel_data=2;
        if(x>=sx-1&&x<=sx+1&&y>=sy-1&&y<=sy+1)pixel_data=4;
    end
    always @(posedge clk)begin
        if(reset)begin phase<=IDLE;state<=0;begin_tag<=0;x<=0;y<=0;end
        else case(phase)
            IDLE:if(start)begin state<=registers;begin_tag<=registers[31:0];x<=0;y<=0;phase<=BEGIN_FRAME;end
            BEGIN_FRAME:if(begin_ready)phase<=STREAM;
            STREAM:if(pixel_ready)begin
                if(x==159)begin x<=0;if(y==119)phase<=IDLE;else y<=y+1'b1;end
                else x<=x+1'b1;
            end
            default:phase<=IDLE;
        endcase
    end
endmodule
