// Offline route probe: an 8-bit observation mux exposes the complete raster
// and diagnostic interface on ordinary board LEDs. It is NOT a video output.
module raster_probe(input wire clock, reset_n, input wire [3:0] select,
                    output reg [7:0] led);
    wire ce_pixel,active_video,hsync,vsync,finished,passed,failed;
    wire [23:0] rgb;
    wire [9:0] x,y;
    status_top core(.clk(clock),.reset(!reset_n),.ce_pixel(ce_pixel),
        .active_video(active_video),.hsync(hsync),.vsync(vsync),.rgb(rgb),
        .x(x),.y(y),.finished(finished),.passed(passed),.failed(failed));
    always @* begin
        case(select)
            0: led=rgb[23:16];
            1: led=rgb[15:8];
            2: led=rgb[7:0];
            3: led=x[7:0];
            4: led=y[7:0];
            5: led={4'b0,x[9:8],y[9:8]};
            6: led={1'b0,failed,passed,finished,active_video,ce_pixel,hsync,vsync};
            default: led=0;
        endcase
    end
endmodule
