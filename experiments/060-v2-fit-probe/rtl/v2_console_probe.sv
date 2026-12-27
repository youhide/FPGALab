// Offline HPS primitive + real GP transport + pooled mailbox console.
// LED mux is diagnostic-only, not HDMI, VGA, or physical audio.
module v2_console_probe(input wire clock,reset_n,input wire[3:0] select,output reg[7:0] led);
    wire [31:0] gp_out,gp_in,host_request,host_reply;
    wire io_enable,fp_enable,io_strobe,claim;
    wire[15:0] io_din,io_dout;
    wire pcm_ready;wire signed[15:0] pcm;
    wire bus_valid,bus_write,bus_ready,bus_rsp_valid,bus_rsp_error,bus_rsp_ready;
    wire [5:0] bus_addr;
    wire [31:0] bus_wdata,bus_rdata;
    wire sample_valid,sample_kind,active_video,image_valid,ce_pixel,hsync,vsync;
    wire signed[15:0] sample;
    wire[31:0] sample_frame,display_tag;
    wire[6:0] sample_index;
    wire[15:0] pixel_x,pixel_y;
    wire[7:0] display_pixel;
    cyclonev_hps_interface_mpu_general_purpose hps(.gp_in(host_reply),.gp_out(host_request));
    hps_word_probe stimulus(clock,!reset_n,host_request,host_reply,io_enable,fp_enable,io_strobe,io_din,claim,io_dout);
    ext_gp_bridge extension(clock,!reset_n,io_enable,fp_enable,io_strobe,io_din,claim,io_dout,gp_out,gp_in);
    pcm_pacer pacer(clock,!reset_n,sample_valid,sample,pcm_ready,pcm);
    gp_mailbox transport(clock,!reset_n,gp_out,gp_in,bus_valid,bus_write,bus_addr,bus_wdata,
        bus_ready,bus_rsp_valid,bus_rsp_error,bus_rdata,bus_rsp_ready);
    pooled_mailbox_console core(.clk(clock),.display_clk(clock),.reset(!reset_n),
        .bus_valid(bus_valid),.bus_write(bus_write),.bus_addr(bus_addr),.bus_wdata(bus_wdata),
        .bus_ready(bus_ready),.bus_rsp_valid(bus_rsp_valid),.bus_rsp_error(bus_rsp_error),.bus_rdata(bus_rdata),.bus_rsp_ready(bus_rsp_ready),
        .play_ready(pcm_ready),.sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),
        .sample_frame(sample_frame),.sample_index(sample_index),.active_video(active_video),.image_valid(image_valid),.ce_pixel(ce_pixel),.hsync(hsync),.vsync(vsync),
        .pixel_x(pixel_x),.pixel_y(pixel_y),.display_tag(display_tag),.display_pixel(display_pixel));
    always @* begin
        case(select)
            0:led=display_pixel;
            1:led={1'b0,ce_pixel,hsync,vsync,sample_valid,sample_kind,active_video,image_valid};
            2:led=pcm[7:0];
            3:led=pcm[15:8];
            4:led=pixel_x[7:0];
            5:led=pixel_y[7:0];
            6:led={1'b0,sample_index};
            7,8,9,10:led=display_tag[(select-7)*8+:8];
            11,12,13,14:led=sample_frame[(select-11)*8+:8];
            default:led={gp_in[31],gp_in[30:28],bus_valid,bus_ready,bus_rsp_valid,bus_rsp_error};
        endcase
    end
endmodule
