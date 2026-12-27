// Staged response validation: private working state is independent of validation fanout.
// The attached core must route every memory mutation through the write interface.
module hybrid_rollback #(
    parameter integer WINDOW_BITS=2,
    parameter integer MEMORY_BITS=12,
    parameter integer REG_BITS=128,
    parameter logic[REG_BITS-1:0] INITIAL_REGS=0
)(
    input logic clk,reset,valid,
    input logic[1:0] op,p1,p2,
    input logic[31:0] correction_frame,
    input logic correction_player,
    input logic[1:0] correction_input,
    output wire ready,
    output logic done,rejected,fault,publish,
    output logic[REG_BITS-1:0] published_regs,
    output wire undo_valid,
    output logic[1:0] undo_op,
    output wire[MEMORY_BITS-1:0] undo_address,
    output wire[31:0] undo_data,undo_target,
    input logic undo_ready,undo_done,undo_rejected,undo_fault,
    input logic[31:0] memory_frame,
    output wire core_req_valid,
    input logic core_req_ready,
    output logic core_restore,
    output logic[3:0] core_inputs,
    output logic[REG_BITS-1:0] core_restore_regs,
    input logic core_rsp_valid,
    output wire core_rsp_ready,
    input logic core_rsp_error,
    input logic[REG_BITS-1:0] core_rsp_regs,
    input logic core_write_valid,
    output wire core_write_ready,
    input logic[MEMORY_BITS-1:0] core_write_address,
    input logic[31:0] core_write_data,
    output wire core_write_done,core_write_error
);
    localparam integer WINDOW=1<<WINDOW_BITS;
    localparam [3:0] IDLE=0,BEGIN_REQ=1,BEGIN_WAIT=2,CORE_REQ=3,CORE_WAIT=4,
        END_REQ=5,END_WAIT=6,REWIND_REQ=7,REWIND_WAIT=8,PREPARE=9,FAULTED=10,VALIDATE=11,COMMIT_CORE=12;
    logic[3:0] phase;
    logic[REG_BITS-1:0] registers[0:WINDOW-1],working;
    logic[3:0] inputs[0:WINDOW-1],next_input;
    logic[WINDOW-1:0] occupied;
    logic[31:0] destination,target,expected_frame;
    localparam integer WORDS=(REG_BITS+31)/32;
    logic pending_error;
    logic[WORDS-1:0] restore_mismatch;
    wire [WORDS*32-1:0] padded_working={{(WORDS*32-REG_BITS){1'b0}},working};
    wire [WORDS*32-1:0] padded_restore={{(WORDS*32-REG_BITS){1'b0}},core_restore_regs};
    wire [WORDS-1:0] word_diff;
    genvar w;
    generate for(w=0;w<WORDS;w=w+1)begin: compare_word
        assign word_diff[w]=padded_working[w*32+:32]!=padded_restore[w*32+:32];
    end endgenerate
    logic replaying,write_pending;
    wire[WINDOW_BITS-1:0] slot=working[WINDOW_BITS-1:0];
    wire[WINDOW_BITS-1:0] correction_slot=correction_frame[WINDOW_BITS-1:0];
    wire[31:0] age=published_regs[31:0]-correction_frame;
    wire forwarding=phase==CORE_WAIT&&!core_restore;
    assign ready=phase==IDLE&&!reset;
    assign core_req_valid=phase==CORE_REQ&&!reset;
    assign core_rsp_ready=phase==CORE_WAIT&&!write_pending&&!core_write_valid&&!reset;
    assign undo_valid=!reset&&((phase==BEGIN_REQ)||(phase==END_REQ)||(phase==REWIND_REQ)||
        (forwarding&&!write_pending&&core_write_valid));
    assign undo_address=forwarding?core_write_address:0;
    assign undo_data=forwarding?core_write_data:0;
    assign undo_target=target;
    assign core_write_ready=forwarding&&!write_pending&&undo_ready&&!reset;
    assign core_write_done=forwarding&&write_pending&&undo_done&&!reset;
    assign core_write_error=undo_rejected||undo_fault;
    always @* begin
        case(phase)
            BEGIN_REQ:undo_op=0;
            END_REQ:undo_op=2;
            REWIND_REQ:undo_op=3;
            default:undo_op=1;
        endcase
    end
    task automatic fail_closed;
        begin fault<=1;done<=1;rejected<=1;phase<=FAULTED;end
    endtask
    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;occupied<=0;working<=INITIAL_REGS;published_regs<=INITIAL_REGS;
            done<=0;rejected<=0;fault<=0;publish<=0;replaying<=0;write_pending<=0;
            core_restore<=0;core_inputs<=0;core_restore_regs<=0;destination<=0;target<=0;next_input<=0;expected_frame<=0;pending_error<=0;restore_mismatch<=0;
        end else begin
            done<=0;rejected<=0;publish<=0;
            case(phase)
                IDLE:if(valid)begin
                    if(op==1)begin
                        registers[slot]<=working;inputs[slot]<={p2,p1};occupied[slot]<=1;
                        next_input<={p2,p1};replaying<=0;phase<=BEGIN_REQ;
                    end else if(op==2&&age>=1&&age<=WINDOW&&occupied[correction_slot]&&registers[correction_slot][31:0]==correction_frame)begin
                        if(correction_player)inputs[correction_slot][3:2]<=correction_input;
                        else inputs[correction_slot][1:0]<=correction_input;
                        target<=correction_frame;destination<=published_regs[31:0];
                        core_restore_regs<=registers[correction_slot];replaying<=1;phase<=REWIND_REQ;
                    end else begin done<=1;rejected<=1;end
                end
                BEGIN_REQ:if(undo_ready)phase<=BEGIN_WAIT;
                BEGIN_WAIT:if(undo_done)begin
                    if(undo_rejected||undo_fault||memory_frame!=working[31:0])fail_closed();
                    else begin core_restore<=0;core_inputs<=next_input;phase<=CORE_REQ;end
                end
                CORE_REQ:if(core_req_ready)phase<=CORE_WAIT;
                CORE_WAIT:begin
                    if(core_write_valid&&core_write_ready)write_pending<=1;
                    if(core_write_done)write_pending<=0;
                    if(undo_fault|| (core_write_done&&core_write_error))fail_closed();
                    else if(core_rsp_valid&&core_rsp_ready)begin
                        // Capture into private working state unconditionally on a
                        // completed response. Publication stays unchanged until commit.
                        expected_frame<=core_restore?target:working[31:0]+32'd1;
                        pending_error<=core_rsp_error;
                        working<=core_rsp_regs;
                        phase<=VALIDATE;
                    end
                end
                VALIDATE:begin
                    if(undo_fault||pending_error||working[31:0]!=expected_frame)fail_closed();
                    else begin restore_mismatch<=word_diff;phase<=COMMIT_CORE;end
                end
                COMMIT_CORE:begin
                    if(undo_fault||(core_restore&&(|restore_mismatch)))fail_closed();
                    else if(core_restore)phase<=PREPARE;
                    else phase<=END_REQ;
                end
                END_REQ:if(undo_ready)phase<=END_WAIT;
                END_WAIT:if(undo_done)begin
                    if(undo_rejected||undo_fault||memory_frame!=working[31:0])fail_closed();
                    else if(replaying&&working[31:0]!=destination)phase<=PREPARE;
                    else begin published_regs<=working;done<=1;publish<=1;phase<=IDLE;end
                end
                REWIND_REQ:if(undo_ready)phase<=REWIND_WAIT;
                REWIND_WAIT:if(undo_done)begin
                    if(undo_rejected||undo_fault||memory_frame!=target)fail_closed();
                    else begin core_restore<=1;phase<=CORE_REQ;end
                end
                PREPARE:begin registers[slot]<=working;next_input<=inputs[slot];phase<=BEGIN_REQ;end
                FAULTED:phase<=FAULTED;
                default:fail_closed();
            endcase
        end
    end
endmodule
