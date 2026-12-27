// Single-clock, double-buffered 160x120 indexed frame -> 640x480 raster.
// Source and scanout share one 50 MHz domain; CE gives nominal 25 MHz pixels.
// No generated/gated clock, physical pins, or vendor PLL in this module.
module scaled_presenter(
    input wire clk,reset,
    input wire begin_valid,input wire[31:0] begin_tag,output wire begin_ready,
    input wire pixel_valid,input wire[7:0] pixel_data,output wire pixel_ready,
    input wire abort,
    output reg ce_pixel,active_video,hsync,vsync,image_valid,
    output reg[9:0] pixel_x,pixel_y,
    output reg[31:0] display_tag,
    output reg[7:0] display_pixel
);
    localparam PIXELS=19200;
    reg[7:0] pixels[0:2*PIXELS-1];
    reg front_bank,writing,pending,has_image,phase;
    reg[14:0] write_index,row_base;
    reg[31:0] writing_tag,pending_tag,front_tag;
    reg[9:0] x,y;
    wire visible=x<640&&y<480;
    wire[15:0] read_address=visible?((front_bank?16'd19200:16'd0)+{1'b0,row_base}+{8'b0,x[9:2]}):16'd0;
    reg[7:0] read_pixel;
    // An unconditional registered read permits block-RAM inference.
    // The first half of each pixel period fetches the next sample.
    always @(posedge clk) read_pixel <= pixels[read_address];
    wire[15:0] write_address=(front_bank?16'd0:16'd19200)+{1'b0,write_index};
    assign begin_ready=!reset&&!writing&&!pending&&!abort;
    assign pixel_ready=!reset&&writing&&!abort;

    always @(posedge clk) begin
        if(reset)begin
            front_bank<=0;writing<=0;pending<=0;has_image<=0;phase<=0;write_index<=0;row_base<=0;
            writing_tag<=0;pending_tag<=0;front_tag<=0;x<=0;y<=0;
            ce_pixel<=0;active_video<=0;hsync<=1;vsync<=1;image_valid<=0;
            pixel_x<=0;pixel_y<=0;display_tag<=0;display_pixel<=0;
        end else begin
            if(abort&&writing)begin writing<=0;write_index<=0;end
            else if(begin_valid&&begin_ready)begin writing<=1;writing_tag<=begin_tag;write_index<=0;end
            else if(pixel_valid&&pixel_ready)begin
                pixels[write_address]<=pixel_data;
                if(write_index==PIXELS-1)begin writing<=0;pending<=1;pending_tag<=writing_tag;end
                else write_index<=write_index+1'b1;
            end
            phase<=~phase;
            ce_pixel<=phase;
            if(phase)begin
                active_video<=visible;hsync<=!(x>=656&&x<752);vsync<=!(y>=490&&y<492);
                image_valid<=has_image;pixel_x<=x;pixel_y<=y;display_tag<=front_tag;
                if(visible&&has_image)display_pixel<=read_pixel;else display_pixel<=0;
                if(x==799)begin
                    x<=0;
                    if(y==524)begin
                        y<=0;row_base<=0;
                        if(pending)begin front_bank<=!front_bank;front_tag<=pending_tag;has_image<=1;pending<=0;end
                    end else begin
                        y<=y+1'b1;
                        if(y<479&&y[1:0]==3)row_base<=row_base+15'd160;
                    end
                end else x<=x+1'b1;
            end
        end
    end
endmodule
