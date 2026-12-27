// Test-only stand-in for the few HPS outputs consumed by the adapter.
// This deliberately does not emulate or reproduce the framework protocol.
module hps_io #(parameter CONF_STR="",VDNUM=1)(
    input clk_sys,
    inout[45:0] HPS_BUS,
    output reg[1:0] buttons=0,
    output reg[127:0] status=0,
    input[127:0] status_in,
    input status_set,
    input[15:0] status_menumask,
    input video_rotated,new_vmode,info_req,
    input[7:0] info,
    input[31:0] sd_lba[VDNUM],
    input[5:0] sd_blk_cnt[VDNUM],
    input[VDNUM-1:0] sd_rd,sd_wr,
    input[7:0] sd_buff_din[VDNUM],
    input ioctl_upload_req,
    input[7:0] ioctl_upload_index,ioctl_din,
    input ioctl_wait,
    input ps2_kbd_clk_in,ps2_kbd_data_in,
    input[2:0] ps2_kbd_led_status,ps2_kbd_led_use,
    input ps2_mouse_clk_in,ps2_mouse_data_in,
    input[15:0] joystick_0_rumble,joystick_1_rumble,joystick_2_rumble,joystick_3_rumble,joystick_4_rumble,joystick_5_rumble,
    input[55:0] joystick_0_ffb,joystick_1_ffb,joystick_2_ffb,joystick_3_ffb,joystick_4_ffb,joystick_5_ffb,
    inout[21:0] gamma_bus,
    inout[35:0] EXT_BUS
);
    // Test-only subset of the public EXT_BUS pass-through wiring.
    assign EXT_BUS[31:16]=HPS_BUS[31:16];
    assign EXT_BUS[35:33]=HPS_BUS[35:33];
    assign HPS_BUS[15:0]=EXT_BUS[32]?EXT_BUS[15:0]:16'hbeef;
endmodule
