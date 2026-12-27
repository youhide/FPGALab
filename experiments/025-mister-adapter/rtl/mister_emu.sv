// Original adapter using the external MiSTer framework interface.
// This file is evaluated with the separately supplied official template.
// It does not drive memory buses or implement the HPS protocol itself.
module emu(
    `include "sys/emu_ports.vh"
);
    localparam CONF_STR={"FPGALab Self Test;;","R[0],Run self-test;","V,v1"};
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
        .gamma_bus(),.EXT_BUS());

    // Release the board reset synchronously. Menu reset restarts the diagnostic
    // but deliberately does not interrupt the video timing counters.
    (* async_reg="true" *) reg[2:0] reset_sync=3'b111;
    always @(posedge CLK_50M or posedge RESET)begin
        if(RESET)reset_sync<=3'b111;
        else reset_sync<={reset_sync[1:0],1'b0};
    end
    wire video_reset=reset_sync[2];
    reg core_reset=1'b1;
    always @(posedge CLK_50M)core_reset<=video_reset||status[0]||buttons[1];

    wire finished,passed,failed;
    wire[15:0] checked_count,restore_count,rejection_count;
    wire[7:0] failure_index;
    wire[2:0] failure_code;
    wire[127:0] observed,expected;
    wire[9:0] x,y;
    wire[23:0] rgb;
    wire negative_hs,negative_vs;
    board_selftest diagnostic(CLK_50M,core_reset,finished,passed,failed,
        checked_count,restore_count,rejection_count,failure_index,failure_code,observed,expected);
    status_video video(CLK_50M,video_reset,finished,passed,failed,
        checked_count,restore_count,rejection_count,failure_index,failure_code,observed,expected,
        CE_PIXEL,VGA_DE,negative_hs,negative_vs,rgb,x,y);
    assign CLK_VIDEO=CLK_50M;
    assign {VGA_R,VGA_G,VGA_B}=rgb;
    // Framework example uses positive-going sync; status_video itself uses negative VGA pulses.
    assign VGA_HS=~negative_hs;
    assign VGA_VS=~negative_vs;
    assign VIDEO_ARX=13'd4;
    assign VIDEO_ARY=13'd3;
    assign LED_USER=finished&&passed;

    // Only framework-facing video and status are used; keep other interfaces quiet.
    assign VGA_SL=2'd0;
    assign VGA_F1=1'b0;
    assign VGA_SCALER=1'b0;
    assign VGA_DISABLE=1'b0;
    assign HDMI_FREEZE=1'b0;
    assign HDMI_BLACKOUT=1'b0;
    assign HDMI_BOB_DEINT=1'b0;
    assign AUDIO_L=16'd0;
    assign AUDIO_R=16'd0;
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
