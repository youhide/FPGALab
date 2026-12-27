// Offline HPS primitive + real GP transport + pooled mailbox console.
// LED mux is diagnostic-only, not HDMI, VGA, or physical audio.
module hps_console_probe(input wire clock,reset_n,input wire[3:0] select,output reg[7:0] led);
    wire [31:0] gp_out,gp_in;
    wire bus_valid,bus_write,bus_ready,bus_rsp_valid,bus_rsp_error,bus_rsp_ready;
    wire [5:0] bus_addr;
    wire [31:0] bus_wdata,bus_rdata;
    wire sample_valid,sample_kind,active_video,image_valid,ce_pixel,hsync,vsync;
    wire signed[15:0] sample;
    wire[31:0] sample_frame,display_tag;
    wire[6:0] sample_index;
    wire[15:0] pixel_x,pixel_y;
    wire[7:0] display_pixel;
    cyclonev_hps_interface_mpu_general_purpose hps(.gp_in(gp_in),.gp_out(gp_out));
    gp_mailbox transport(clock,!reset_n,gp_out,gp_in,bus_valid,bus_write,bus_addr,bus_wdata,
        bus_ready,bus_rsp_valid,bus_rsp_error,bus_rdata,bus_rsp_ready);
    pooled_mailbox_console core(.clk(clock),.display_clk(clock),.reset(!reset_n),
        .bus_valid(bus_valid),.bus_write(bus_write),.bus_addr(bus_addr),.bus_wdata(bus_wdata),
        .bus_ready(bus_ready),.bus_rsp_valid(bus_rsp_valid),.bus_rsp_error(bus_rsp_error),.bus_rdata(bus_rdata),.bus_rsp_ready(bus_rsp_ready),
        .play_ready(1'b1),.sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),
        .sample_frame(sample_frame),.sample_index(sample_index),.active_video(active_video),.image_valid(image_valid),.ce_pixel(ce_pixel),.hsync(hsync),.vsync(vsync),
        .pixel_x(pixel_x),.pixel_y(pixel_y),.display_tag(display_tag),.display_pixel(display_pixel));
    always @* begin
        case(select)
            0:led=display_pixel;
            1:led={1'b0,ce_pixel,hsync,vsync,sample_valid,sample_kind,active_video,image_valid};
            2:led=sample[7:0];
            3:led=sample[15:8];
            4:led=pixel_x[7:0];
            5:led=pixel_y[7:0];
            6:led={1'b0,sample_index};
            7,8,9,10:led=display_tag[(select-7)*8+:8];
            11,12,13,14:led=sample_frame[(select-11)*8+:8];
            default:led={gp_in[31],gp_in[30:28],bus_valid,bus_ready,bus_rsp_valid,bus_rsp_error};
        endcase
    end
endmodule
