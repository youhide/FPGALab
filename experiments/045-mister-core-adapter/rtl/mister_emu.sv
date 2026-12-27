// Original adapter using the external MiSTer framework interface.
// Uses the external framework and its core-specific extension bus.
// No direct HPS primitive or physical board register access.
module emu(
    `include "sys/emu_ports.vh"
);
    localparam CONF_STR={"FPGALab Console;;","R[0],Reset lab;","V,v1"};
    wire [35:0] extension_bus;
    wire[127:0] status;
    wire[1:0] buttons;
    wire[31:0] sd_lba_unused[2];
    wire[5:0] sd_blk_unused[2];
    wire[7:0] sd_data_unused[2];
    assign sd_lba_unused[0]=0;
    assign sd_blk_unused[0]=0;
    assign sd_data_unused[0]=0;
    assign sd_lba_unused[1]=0;
    assign sd_blk_unused[1]=0;
    assign sd_data_unused[1]=0;
    hps_io #(.CONF_STR(CONF_STR),.VDNUM(2)) framework_io(
        .clk_sys(CLK_50M),.HPS_BUS(HPS_BUS),.buttons(buttons),.status(status),
        .status_in(128'd0),.status_set(1'b0),.status_menumask(16'd0),
        .video_rotated(1'b0),.new_vmode(1'b0),.info_req(1'b0),.info(8'd0),
        .sd_lba(sd_lba_unused),.sd_blk_cnt(sd_blk_unused),.sd_rd(2'b00),.sd_wr(2'b00),
        .sd_buff_din(sd_data_unused),.ioctl_upload_req(1'b0),.ioctl_upload_index(8'd0),
        .ioctl_din(8'd0),.ioctl_wait(1'b0),
        .ps2_kbd_clk_in(1'b1),.ps2_kbd_data_in(1'b1),.ps2_kbd_led_status(3'd0),.ps2_kbd_led_use(3'd0),
        .ps2_mouse_clk_in(1'b1),.ps2_mouse_data_in(1'b1),
        .joystick_0_rumble(16'd0),.joystick_1_rumble(16'd0),.joystick_2_rumble(16'd0),
        .joystick_3_rumble(16'd0),.joystick_4_rumble(16'd0),.joystick_5_rumble(16'd0),
        .joystick_0_ffb(56'd0),.joystick_1_ffb(56'd0),.joystick_2_ffb(56'd0),
        .joystick_3_ffb(56'd0),.joystick_4_ffb(56'd0),.joystick_5_ffb(56'd0),
        .gamma_bus(),.EXT_BUS(extension_bus));

    (* async_reg="true" *) reg[2:0] reset_sync=3'b111;
    always @(posedge CLK_50M or posedge RESET)begin
        if(RESET)reset_sync<=3'b111;
        else reset_sync<={reset_sync[1:0],1'b0};
    end
    reg core_reset=1'b1;
    always @(posedge CLK_50M)core_reset<=reset_sync[2]||status[0]||buttons[1];
    wire [31:0] gp_out,gp_in;
    wire claim;
    wire [15:0] extension_reply;
    ext_gp_bridge ext(CLK_50M,core_reset,extension_bus[34],extension_bus[35],extension_bus[33],
        extension_bus[31:16],claim,extension_reply,gp_out,gp_in);
    assign extension_bus[32]=claim;
    assign extension_bus[15:0]=extension_reply;
    wire bus_valid,bus_write,bus_ready,bus_rsp_valid,bus_rsp_error,bus_rsp_ready;
    wire [5:0] bus_addr;
    wire [31:0] bus_wdata,bus_rdata;
    gp_mailbox transport(CLK_50M,core_reset,gp_out,gp_in,bus_valid,bus_write,bus_addr,bus_wdata,
        bus_ready,bus_rsp_valid,bus_rsp_error,bus_rdata,bus_rsp_ready);
    wire sample_valid,sample_kind,active_video,image_valid,negative_hs,negative_vs,pcm_ready;
    wire signed [15:0] sample,pcm;
    wire [31:0] sample_frame,display_tag;
    wire [6:0] sample_index;
    wire [15:0] x,y;
    wire [7:0] pixel;
    pooled_mailbox_console console(.clk(CLK_50M),.display_clk(CLK_50M),.reset(core_reset),
        .bus_valid(bus_valid),.bus_write(bus_write),.bus_addr(bus_addr),.bus_wdata(bus_wdata),
        .bus_ready(bus_ready),.bus_rsp_valid(bus_rsp_valid),.bus_rsp_error(bus_rsp_error),.bus_rdata(bus_rdata),.bus_rsp_ready(bus_rsp_ready),
        .play_ready(pcm_ready),.sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),
        .sample_frame(sample_frame),.sample_index(sample_index),.active_video(active_video),.image_valid(image_valid),
        .ce_pixel(CE_PIXEL),.hsync(negative_hs),.vsync(negative_vs),.pixel_x(x),.pixel_y(y),.display_tag(display_tag),.display_pixel(pixel));
    pcm_pacer pacer(CLK_50M,core_reset,sample_valid,sample,pcm_ready,pcm);
    reg[23:0] rgb;
    always @* begin
        case(pixel)
            0:rgb=24'h0b1625;
            1:rgb=24'h142941;
            2:rgb=24'h84f1ff;
            3:rgb=24'hfbb77b;
            4:rgb=24'hf0f7fc;
            5:rgb=24'h536d85;
            default:rgb=24'h000000;
        endcase
    end
    assign CLK_VIDEO=CLK_50M;
    assign {VGA_R,VGA_G,VGA_B}=active_video&&image_valid?rgb:24'd0;
    assign VGA_DE=active_video;
    assign VGA_HS=~negative_hs;
    assign VGA_VS=~negative_vs;
    assign VIDEO_ARX=13'd4;
    assign VIDEO_ARY=13'd3;
    assign LED_USER=image_valid;
    // Only framework-facing video and status are used; keep other interfaces quiet.
    assign VGA_SL=2'd0;
    assign VGA_F1=1'b0;
    assign VGA_SCALER=1'b0;
    assign VGA_DISABLE=1'b0;
    assign HDMI_FREEZE=1'b0;
    assign HDMI_BLACKOUT=1'b0;
    assign HDMI_BOB_DEINT=1'b0;
    assign AUDIO_L=pcm;
    assign AUDIO_R=pcm;
    assign AUDIO_S=1'b1;
    assign AUDIO_MIX=2'd0;
    assign LED_POWER=2'd0;
    assign LED_DISK=2'd0;
    assign BUTTONS=2'd0;
    assign ADC_BUS=4'bz;
    assign USER_OUT=7'h7f;
    assign UART_RTS=1'b0;
    assign UART_TXD=1'b0;
    assign UART_DTR=1'b0;
    assign SD_SCK=1'bz;
    assign SD_MOSI=1'bz;
    assign SD_CS=1'bz;
    assign SDRAM_DQ=16'bz;
    assign SDRAM_A=13'bz;
    assign SDRAM_BA=2'bz;
    assign SDRAM_CLK=1'bz;
    assign SDRAM_CKE=1'bz;
    assign SDRAM_DQML=1'bz;
    assign SDRAM_DQMH=1'bz;
    assign SDRAM_nWE=1'bz;
    assign SDRAM_nCAS=1'bz;
    assign SDRAM_nRAS=1'bz;
    assign SDRAM_nCS=1'bz;
    assign DDRAM_CLK=1'b0;
    assign DDRAM_BURSTCNT=8'd0;
    assign DDRAM_ADDR=29'd0;
    assign DDRAM_DIN=64'd0;
    assign DDRAM_BE=8'd0;
    assign DDRAM_RD=1'b0;
    assign DDRAM_WE=1'b0;
`ifdef MISTER_DUAL_SDRAM
    assign SDRAM2_DQ=16'bz;
    assign SDRAM2_A=13'bz;
    assign SDRAM2_BA=2'bz;
    assign SDRAM2_CLK=1'bz;
    assign SDRAM2_nWE=1'bz;
    assign SDRAM2_nCAS=1'bz;
    assign SDRAM2_nRAS=1'bz;
    assign SDRAM2_nCS=1'bz;
`endif
`ifdef MISTER_FB
    assign FB_EN=1'b0;
    assign FB_FORMAT=5'd0;
    assign FB_WIDTH=12'd0;
    assign FB_HEIGHT=12'd0;
    assign FB_BASE=32'd0;
    assign FB_STRIDE=14'd0;
    assign FB_FORCE_BLANK=1'b0;
`ifdef MISTER_FB_PALETTE
    assign FB_PAL_CLK=1'b0;
    assign FB_PAL_ADDR=8'd0;
    assign FB_PAL_DOUT=24'd0;
    assign FB_PAL_WR=1'b0;
`endif
`endif
endmodule
