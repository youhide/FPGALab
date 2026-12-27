// Autonomous original test-pattern source with ordinary LED observation.
// The raster is not routed to physical video pins in this offline probe.
module scanout_probe(input wire clock,reset_n,input wire[3:0] select,output reg[7:0] led);
    wire begin_ready,pixel_ready,ce,active_video,hsync,vsync,image_valid;
    wire [9:0] x,y;
    wire [31:0] display_tag;
    wire [7:0] display_pixel;
    reg[7:0] sx,sy;
    reg[31:0] tag;
    reg sending;
    wire begin_valid=!sending;
    wire[7:0] pattern={sx[6:3],sy[6:3]}^tag[7:0];
    always @(posedge clock)begin
        if(!reset_n)begin sx<=0;sy<=0;tag<=1;sending<=0;end
        else begin
            if(begin_valid&&begin_ready)begin sx<=0;sy<=0;sending<=1;end
            else if(sending&&pixel_ready)begin
                if(sx==159)begin
                    sx<=0;
                    if(sy==119)begin sy<=0;sending<=0;tag<=tag+1;end
                    else sy<=sy+1;
                end else sx<=sx+1;
            end
        end
    end
    scaled_presenter dut(clock,!reset_n,begin_valid,tag,begin_ready,sending,pattern,pixel_ready,1'b0,
        ce,active_video,hsync,vsync,image_valid,x,y,display_tag,display_pixel);
    always @* begin
        case(select)
            0:led=display_pixel;
            1:led=x[7:0];2:led=y[7:0];3:led={4'b0,x[9:8],y[9:8]};
            4:led={3'b0,ce,active_video,hsync,vsync,image_valid};
            5,6,7,8:led=display_tag[(select-5)*8+:8];
            default:led=0;
        endcase
    end
endmodule
