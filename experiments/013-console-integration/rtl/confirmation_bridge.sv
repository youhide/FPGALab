// Connect reversible execution to irreversible audio and presentation.
// The external host supplies consecutive confirmation commands. No network
// authentication or clock pacing is implemented here.
module confirmation_bridge #(
    parameter integer WINDOW=4
)(
    input logic clk,reset,
    input logic host_valid,
    input logic[1:0] host_op,
    input logic[31:0] correction_frame,published_frame,
    output wire host_ready,host_done,host_rejected,
    output wire cpu_valid,
    input logic cpu_ready,cpu_done,cpu_rejected,cpu_fault,
    input logic[31:0] confirmed_next,
    input logic confirm_valid,
    input logic[31:0] confirm_frame,
    output wire confirm_ready,confirm_done,confirm_rejected,render_allowed,
    input logic raw_core_rsp_valid,core_restore,raw_core_rsp_error,
    input logic[255:0] raw_core_rsp_regs,
    input logic controller_rsp_ready,
    output wire controller_rsp_valid,raw_core_rsp_ready,
    output wire gate_valid,gate_confirm,
    output wire[31:0] gate_frame,
    output wire[1:0] gate_events,
    input logic gate_ready,gate_done,gate_rejected
);
    logic local_reject,confirm_running;
    wire block_command=(host_op==1&&published_frame-confirmed_next>=WINDOW)||
        (host_op==2&&correction_frame-confirmed_next>=WINDOW);
    assign host_ready=cpu_ready&&!cpu_fault&&gate_ready&&!confirm_running&&!confirm_valid&&!reset;
    assign cpu_valid=host_valid&&host_ready&&!block_command;
    assign host_done=cpu_done||local_reject;
    assign host_rejected=(cpu_done&&cpu_rejected)||local_reject;
    assign confirm_ready=cpu_ready&&!cpu_fault&&gate_ready&&!confirm_running&&!reset;
    assign confirm_done=confirm_running&&gate_done;
    assign confirm_rejected=confirm_done&&gate_rejected;
    assign render_allowed=cpu_ready&&!cpu_fault&&!confirm_running&&!confirm_valid&&!host_valid&&
        published_frame==confirmed_next&&!reset;
    wire step_result=!core_restore&&!raw_core_rsp_error;
    assign controller_rsp_valid=raw_core_rsp_valid&&(!step_result||gate_ready);
    assign raw_core_rsp_ready=controller_rsp_ready&&(!step_result||gate_ready);
    wire accepted_yield=raw_core_rsp_valid&&raw_core_rsp_ready&&step_result;
    assign gate_valid=accepted_yield||(confirm_valid&&confirm_ready);
    assign gate_confirm=!accepted_yield;
    assign gate_frame=accepted_yield?raw_core_rsp_regs[31:0]-32'd1:confirm_frame;
    assign gate_events={raw_core_rsp_regs[160],raw_core_rsp_regs[159:128]!=0};
    always @(posedge clk)begin
        if(reset)begin local_reject<=0;confirm_running<=0;end
        else begin
            local_reject<=host_valid&&host_ready&&block_command;
            if(confirm_valid&&confirm_ready)confirm_running<=1;
            else if(confirm_done)confirm_running<=0;
        end
    end
endmodule
