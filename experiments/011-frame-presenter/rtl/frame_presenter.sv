// Double-buffered indexed pixel stream with asynchronous clock handoff.
// Source owns the back bank; destination swaps only at a raster boundary.
// Both clock domains must be reset together. CDC requires hardware constraints
// and physical implementation validation; this is an RTL simulation study.
module frame_presenter #(
    parameter integer WIDTH=160,HEIGHT=120,H_TOTAL=192,V_TOTAL=132,
    parameter integer PIXELS=WIDTH*HEIGHT,
    parameter integer INDEX_BITS=$clog2(PIXELS)
)(
    input logic source_clk,source_reset,
    input logic begin_valid,
    input logic[31:0] begin_tag,
    output wire begin_ready,
    input logic pixel_valid,
    input logic[7:0] pixel_data,
    output wire pixel_ready,
    input logic abort,
    input logic display_clk,display_reset,
    output logic active_video,image_valid,
    output logic[15:0] pixel_x,pixel_y,
    output logic[31:0] display_tag,
    output logic[7:0] display_pixel
);
    // Two independent clocked RAM ports; only the owner may access each bank.
    logic[7:0] pixels[0:2*PIXELS-1];
    logic write_bank,writing,request_toggle;
    logic[INDEX_BITS-1:0] index;
    logic[31:0] writing_tag,pending_tag;
    logic front_bank,ack_toggle,has_image;
    logic[31:0] front_tag;
    (* async_reg="true" *) logic ack1,ack2;
    (* async_reg="true" *) logic req1,req2;
    logic[15:0] x,y;
    wire pending=request_toggle!=ack2;
    wire visible=x<WIDTH&&y<HEIGHT;
    assign begin_ready=!writing&&!pending&&!source_reset&&!abort;
    assign pixel_ready=writing&&!source_reset&&!abort;

    always @(posedge source_clk)begin
        if(source_reset)begin
            ack1<=0;ack2<=0;write_bank<=1;writing<=0;request_toggle<=0;
            index<=0;writing_tag<=0;pending_tag<=0;
        end else begin
            ack1<=ack_toggle;ack2<=ack1;
            // The ack identifies which completed back bank is now front.
            // Toggle only after ownership has crossed back to the source.
            if(!writing&&!pending)write_bank<=!ack2;
            if(abort&&writing)begin writing<=0;index<=0;end
            else if(begin_valid&&begin_ready)begin
                write_bank<=!ack2;writing<=1;writing_tag<=begin_tag;index<=0;
            end else if(pixel_valid&&pixel_ready)begin
                pixels[write_bank*PIXELS+index]<=pixel_data;
                if(index==PIXELS-1)begin
                    writing<=0;pending_tag<=writing_tag;request_toggle<=~request_toggle;
                end else index<=index+1'b1;
            end
        end
    end

    always @(posedge display_clk)begin
        if(display_reset)begin
            req1<=0;req2<=0;front_bank<=0;ack_toggle<=0;has_image<=0;front_tag<=0;
            x<=0;y<=0;active_video<=0;image_valid<=0;display_tag<=0;display_pixel<=0;pixel_x<=0;pixel_y<=0;
        end else begin
            req1<=request_toggle;req2<=req1;
            active_video<=visible;image_valid<=has_image;pixel_x<=x;pixel_y<=y;display_tag<=front_tag;
            if(visible&&has_image)display_pixel<=pixels[front_bank*PIXELS+y*WIDTH+x];
            else display_pixel<=0;
            if(x==H_TOTAL-1)begin
                x<=0;
                if(y==V_TOTAL-1)begin
                    y<=0;
                    if(req2!=ack_toggle)begin
                        front_bank<=req2;front_tag<=pending_tag;has_image<=1;ack_toggle<=req2;
                    end
                end else y<=y+1'b1;
            end else x<=x+1'b1;
        end
    end
endmodule
