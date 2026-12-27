// Offline experiment: isolate diagnostic result fanout from raster decoding.
module raster_registered(input wire clock, reset_n, input wire [3:0] select,
                         output reg [7:0] led);
    wire ce_pixel,active_video,hsync,vsync,finished,passed,failed;
    wire [23:0] rgb;
    wire [9:0] x,y;
    wire [15:0] checked,restores,rejections;
    wire [7:0] failure_index;
    wire [2:0] failure_code;
    wire [127:0] observed,expected;
    reg vf,vp,vfail;
    reg [15:0] vc,vr,vj;
    reg [7:0] vi;
    reg [2:0] ve;
    reg [127:0] vo,vx;
    board_selftest diagnostic(clock,!reset_n,finished,passed,failed,checked,restores,rejections,
        failure_index,failure_code,observed,expected);
    always @(posedge clock) begin
        if(!reset_n)begin
            vf<=0;vp<=0;vfail<=0;vc<=0;vr<=0;vj<=0;vi<=0;ve<=0;vo<=0;vx<=0;
        end else begin
            vf<=finished;vp<=passed;vfail<=failed;
            vc<=checked;vr<=restores;vj<=rejections;
            vi<=failure_index;ve<=failure_code;vo<=observed;vx<=expected;
        end
    end
    status_video video(clock,!reset_n,vf,vp,vfail,vc,vr,vj,vi,ve,vo,vx,
        ce_pixel,active_video,hsync,vsync,rgb,x,y);
    always @* begin
        case(select)
            0: led=rgb[23:16];
            1: led=rgb[15:8];
            2: led=rgb[7:0];
            3: led=x[7:0];
            4: led=y[7:0];
            5: led={4'b0,x[9:8],y[9:8]};
            6: led={1'b0,vfail,vp,vf,active_video,ce_pixel,hsync,vsync};
            default: led=0;
        endcase
    end
endmodule
