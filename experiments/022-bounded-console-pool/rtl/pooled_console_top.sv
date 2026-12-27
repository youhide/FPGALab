// Integrated console using four pooled pages for an immutable one-store-per-frame CPU.
// Board pin assignments, clock generation, HDMI and host bus are deliberately external.
module pooled_console_top #(parameter VIDEO_SHARED_CLOCK=1)(
    input logic clk,display_clk,system_reset,
    output wire boot_ready,
    input logic valid,
    input logic[1:0] op,p1,p2,
    input logic[31:0] correction_frame,
    input logic correction_player,
    input logic[1:0] correction_input,
    output wire host_ready,host_done,host_rejected,
    output wire fault,
    output wire[255:0] published_regs,
    output wire[31:0] memory_frame,confirmed_next,retained_floor,
    output wire[2:0] allocated_pages,
    input logic confirm_valid,
    input logic[31:0] confirm_frame,
    output wire confirm_ready,confirm_done,confirm_rejected,
    input logic render_start,play_ready,
    output wire render_allowed,render_ready,
    output wire event_valid,event_kind,
    output wire[31:0] event_frame,
    output wire sample_valid,sample_kind,
    output wire signed[15:0] sample,
    output wire[31:0] sample_frame,
    output wire[6:0] sample_index,
    output wire active_video,image_valid,
    output wire[15:0] pixel_x,pixel_y,
    output wire[31:0] display_tag,
    output wire[7:0] display_pixel
);
    localparam WORDS=4096,DEPTH=WORDS+4*32,ADDR_BITS=$clog2(DEPTH);
    wire reset=system_reset||!boot_ready;
    wire raster_clk=VIDEO_SHARED_CLOCK?clk:display_clk;
    // Asynchronous assertion and synchronous release in the independent display domain.
    (* async_reg="true" *) logic[1:0] display_reset_sync;
    always @(posedge raster_clk or posedge reset)begin
        if(reset)display_reset_sync<=2'b11;
        else display_reset_sync<={display_reset_sync[0],1'b0};
    end
    wire display_reset=display_reset_sync[1];
    wire ready,done,rejected,publish;
    wire raw_rsp_valid,raw_rsp_ready,gate_valid,gate_confirm,gate_ready,gate_done,gate_rejected;
    wire [1:0] gate_events;
    wire undo_valid,undo_ready,undo_done,undo_rejected,undo_fault,frame_open;
    wire[1:0] undo_op;
    wire[11:0] undo_address,core_write_address,load_addr;
    wire core_req_valid,core_req_ready,core_restore,core_rsp_valid,core_rsp_ready,core_rsp_error;
    wire[3:0] core_inputs;
    wire core_write_valid,core_write_ready,core_write_done,core_write_error,load_valid,load_ready,load_rsp_valid,load_error,load_rsp_ready;
    wire a_valid,a_write,a_ready,a_rsp_valid,a_error,a_rsp_ready;
    wire[ADDR_BITS-1:0] a_addr,addr;
    wire[31:0] a_wdata,a_rdata,wdata,rdata;
    wire req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    wire cpu_valid;
    wire[31:0] gate_frame,begin_tag;
    wire event_ready,begin_valid,begin_ready,pixel_valid,pixel_ready;
    wire[7:0] pixel_data;
    wire[255:0] core_restore_regs,core_rsp_regs;
    wire[31:0] undo_data,undo_target,core_write_data,load_data;
    hybrid_rollback #(.REG_BITS(256),.INITIAL_REGS(256'd0)) ctrl(clk,reset,cpu_valid,op,p1,p2,correction_frame,correction_player,correction_input,
        ready,done,rejected,fault,publish,published_regs,undo_valid,undo_op,undo_address,undo_data,undo_target,
        undo_ready,undo_done,undo_rejected,undo_fault,memory_frame,core_req_valid,core_req_ready,core_restore,
        core_inputs,core_restore_regs,core_rsp_valid,core_rsp_ready,core_rsp_error,core_rsp_regs,
        core_write_valid,core_write_ready,core_write_address,core_write_data,core_write_done,core_write_error);
    wire pool_valid,pool_ready,pool_done,pool_rejected,pool_full,pool_fault;
    wire[2:0] pool_op;
    wire[11:0] pool_address;
    wire[31:0] pool_data,pool_target;
    pool_adapter adapter(clk,reset,undo_valid,undo_op,undo_address,undo_data,undo_target,confirmed_next,
        undo_ready,undo_done,undo_rejected,undo_fault,retained_floor,pool_valid,pool_op,pool_address,pool_data,pool_target,
        pool_ready,pool_done,pool_rejected,pool_fault,pool_full);
    pooled_undo #(.POOL_BITS(2)) undo(clk,reset,pool_valid,pool_op,pool_address,pool_data,pool_target,
        pool_ready,pool_done,pool_rejected,pool_full,pool_fault,frame_open,memory_frame,retained_floor,allocated_pages,
        a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rdata,a_rsp_ready);
    memory_arbiter #(.ADDR_BITS(ADDR_BITS)) arb(clk,reset,a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rsp_ready,a_rdata,
        load_valid,load_addr,load_ready,load_rsp_valid,load_error,load_rsp_ready,load_data,
        req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rsp_ready,rdata);
    console_ram #(.DEPTH(DEPTH),.ADDR_BITS(ADDR_BITS)) mem(clk,system_reset,boot_ready,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
    tiny_cpu cpu(clk,reset,core_req_valid,core_restore,core_inputs,core_restore_regs,core_req_ready,
        raw_rsp_valid,core_rsp_error,raw_rsp_ready,core_rsp_regs,
        core_write_valid,core_write_ready,core_write_done,core_write_error,core_write_address,core_write_data,
        load_valid,load_ready,load_rsp_valid,load_error,load_rsp_ready,load_addr,load_data);

    confirmation_bridge bridge(clk,reset,valid,op,correction_frame,published_regs[31:0],
        host_ready,host_done,host_rejected,cpu_valid,ready,done,rejected,fault,confirmed_next,
        confirm_valid,confirm_frame,confirm_ready,confirm_done,confirm_rejected,render_allowed,
        raw_rsp_valid,core_restore,core_rsp_error,core_rsp_regs,core_rsp_ready,core_rsp_valid,raw_rsp_ready,
        gate_valid,gate_confirm,gate_frame,gate_events,gate_ready,gate_done,gate_rejected);
    event_gate #(.WINDOW_BITS(2)) audio_gate(clk,reset,gate_valid,gate_confirm,gate_frame,gate_events,
        gate_ready,gate_done,gate_rejected,confirmed_next,event_valid,event_ready,event_frame,event_kind);
    test_pulse audio_sink(clk,reset,event_valid,event_kind,event_frame,event_ready,
        sample_valid,play_ready,sample,sample_frame,sample_kind,sample_index);
    console_renderer render(clk,reset,render_start&&render_allowed,published_regs,
        render_ready,begin_valid,begin_tag,begin_ready,pixel_valid,pixel_data,pixel_ready);
    frame_presenter video(clk,reset,begin_valid,begin_tag,begin_ready,pixel_valid,pixel_data,pixel_ready,1'b0,
        raster_clk,display_reset,active_video,image_valid,pixel_x,pixel_y,display_tag,display_pixel);
endmodule
