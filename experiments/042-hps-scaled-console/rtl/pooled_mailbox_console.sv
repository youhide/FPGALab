// Board-neutral MMIO shell. The external master must already be in clk's domain.
module pooled_mailbox_console #(parameter VIDEO_SHARED_CLOCK=1)(
    input logic clk,display_clk,reset,
    input logic bus_valid,bus_write,
    input logic[5:0] bus_addr,
    input logic[31:0] bus_wdata,
    output wire bus_ready,bus_rsp_valid,bus_rsp_error,
    output wire[31:0] bus_rdata,
    input logic bus_rsp_ready,
    input logic play_ready,
    output wire sample_valid,sample_kind,
    output wire signed[15:0] sample,
    output wire[31:0] sample_frame,
    output wire[6:0] sample_index,
    output wire active_video,image_valid,ce_pixel,hsync,vsync,
    output wire[15:0] pixel_x,pixel_y,
    output wire[31:0] display_tag,
    output wire[7:0] display_pixel
);
    wire boot_ready,fault,host_valid,host_ready,host_done,host_rejected;
    wire[1:0] host_op,p1,p2,correction_input;
    wire[31:0] correction_frame,confirm_frame,confirmed_next,memory_frame,event_frame;
    wire correction_player,confirm_valid,confirm_ready,confirm_done,confirm_rejected;
    wire render_start,render_allowed,render_ready,event_valid,event_kind;
    wire[255:0] published_regs;
    host_mailbox mailbox(.clk(clk),.reset(reset),.boot_ready(boot_ready),.fault(fault),
        .bus_valid(bus_valid),.bus_write(bus_write),.bus_addr(bus_addr),.bus_wdata(bus_wdata),
        .bus_ready(bus_ready),.bus_rsp_valid(bus_rsp_valid),.bus_rsp_error(bus_rsp_error),
        .bus_rdata(bus_rdata),.bus_rsp_ready(bus_rsp_ready),
        .host_valid(host_valid),.host_op(host_op),.p1(p1),.p2(p2),
        .correction_frame(correction_frame),.correction_player(correction_player),.correction_input(correction_input),
        .host_ready(host_ready),.host_done(host_done),.host_rejected(host_rejected),
        .confirm_valid(confirm_valid),.confirm_frame(confirm_frame),.confirm_ready(confirm_ready),
        .confirm_done(confirm_done),.confirm_rejected(confirm_rejected),
        .render_start(render_start),.render_allowed(render_allowed),.render_ready(render_ready),
        .published_regs(published_regs),.confirmed_next(confirmed_next));
    pooled_console_top #(.VIDEO_SHARED_CLOCK(VIDEO_SHARED_CLOCK)) console(.clk(clk),.display_clk(display_clk),.system_reset(reset),.boot_ready(boot_ready),
        .valid(host_valid),.op(host_op),.p1(p1),.p2(p2),.correction_frame(correction_frame),
        .correction_player(correction_player),.correction_input(correction_input),
        .host_ready(host_ready),.host_done(host_done),.host_rejected(host_rejected),.fault(fault),
        .published_regs(published_regs),.memory_frame(memory_frame),.confirmed_next(confirmed_next),
        .confirm_valid(confirm_valid),.confirm_frame(confirm_frame),.confirm_ready(confirm_ready),
        .confirm_done(confirm_done),.confirm_rejected(confirm_rejected),.render_start(render_start),
        .play_ready(play_ready),.render_allowed(render_allowed),.render_ready(render_ready),
        .event_valid(event_valid),.event_kind(event_kind),.event_frame(event_frame),
        .sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),.sample_frame(sample_frame),
        .sample_index(sample_index),.active_video(active_video),.image_valid(image_valid),.ce_pixel(ce_pixel),.hsync(hsync),.vsync(vsync),
        .pixel_x(pixel_x),.pixel_y(pixel_y),.display_tag(display_tag),.display_pixel(display_pixel));
endmodule
