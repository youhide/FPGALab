// Rollback over a word-stream checkpoint store. The core stages restores
// and commits them only after a complete successful read and core import.
module streamed_rollback #(
    parameter integer WINDOW_BITS=2
)(
    input logic clk,reset,
    input logic valid,
    input logic [1:0] op,p1,p2,
    input logic [31:0] correction_frame,
    input logic correction_player,
    input logic [1:0] correction_input,
    output wire ready,
    output logic done,rejected,fault,publish,
    output logic [31:0] published_frame,
    output wire store_cmd_valid,
    output wire store_cmd_write,
    output wire [WINDOW_BITS-1:0] store_cmd_slot,
    output wire [31:0] store_cmd_tag,
    input logic store_cmd_ready,store_done,store_failed,
    input logic [31:0] store_out_tag,
    output wire store_abort,
    output wire core_req_valid,
    input logic core_req_ready,
    output logic [1:0] core_req_op, // step, export, import, commit import
    output logic [3:0] core_req_inputs,
    input logic core_rsp_valid,
    output wire core_rsp_ready,
    input logic core_rsp_error,
    input logic [31:0] core_rsp_frame
);
    localparam integer WINDOW=1<<WINDOW_BITS;
    localparam [2:0] IDLE=0,STORE_REQ=1,CORE_REQ=2,STREAM_WAIT=3,CORE_WAIT=4,PREPARE=5,FAULTED=6;
    localparam [1:0] STEP=0,EXPORT=1,IMPORT=2,COMMIT_IMPORT=3;
    logic[2:0] phase;
    logic[3:0] history[0:WINDOW-1],next_inputs;
    logic[31:0] saved_frame[0:WINDOW-1],working_frame,target_frame,end_frame;
    logic[WINDOW-1:0] occupied;
    logic replaying,store_seen,core_seen;
    wire[31:0] age=published_frame-correction_frame;
    wire[WINDOW_BITS-1:0] correction_slot=correction_frame[WINDOW_BITS-1:0];
    wire[WINDOW_BITS-1:0] slot=working_frame[WINDOW_BITS-1:0];
    assign ready=phase==IDLE&&!reset;
    assign store_cmd_valid=phase==STORE_REQ&&!reset;
    assign store_cmd_write=core_req_op==EXPORT;
    assign store_cmd_tag=core_req_op==EXPORT?working_frame:target_frame;
    assign store_cmd_slot=store_cmd_tag[WINDOW_BITS-1:0];
    assign core_req_valid=phase==CORE_REQ&&!reset;
    assign core_rsp_ready=(phase==STREAM_WAIT||phase==CORE_WAIT)&&!reset;
    assign store_abort=phase==FAULTED;

    task automatic quarantine;
        begin fault<=1;rejected<=1;done<=1;phase<=FAULTED;end
    endtask

    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;occupied<=0;working_frame<=0;target_frame<=0;end_frame<=0;
            published_frame<=0;done<=0;rejected<=0;fault<=0;publish<=0;
            replaying<=0;store_seen<=0;core_seen<=0;core_req_op<=0;core_req_inputs<=0;next_inputs<=0;
        end else begin
            done<=0;rejected<=0;publish<=0;
            case(phase)
                IDLE:if(valid)begin
                    if(op==1)begin
                        history[slot]<={p2,p1};saved_frame[slot]<=working_frame;occupied[slot]<=1;
                        next_inputs<={p2,p1};replaying<=0;core_req_op<=EXPORT;phase<=STORE_REQ;
                    end else if(op==2&&age>=1&&age<=WINDOW&&occupied[correction_slot]&&saved_frame[correction_slot]==correction_frame)begin
                        if(correction_player)history[correction_slot][3:2]<=correction_input;
                        else history[correction_slot][1:0]<=correction_input;
                        target_frame<=correction_frame;end_frame<=published_frame;
                        replaying<=1;core_req_op<=IMPORT;phase<=STORE_REQ;
                    end else begin done<=1;rejected<=1;end
                end
                STORE_REQ:if(store_cmd_ready)begin store_seen<=0;core_seen<=0;phase<=CORE_REQ;end
                CORE_REQ:begin
                    if((core_req_op==EXPORT||core_req_op==IMPORT)&&store_done&&store_failed)quarantine();
                    else if(core_req_ready)begin
                        if(core_req_op==EXPORT||core_req_op==IMPORT)phase<=STREAM_WAIT;
                        else phase<=CORE_WAIT;
                    end
                end
                STREAM_WAIT:begin
                    if((store_done&&store_failed)||
                        (core_rsp_valid&&(core_rsp_error||
                         core_rsp_frame!=(core_req_op==EXPORT?working_frame:target_frame))))quarantine();
                    else begin
                        if(store_done)begin
                            if(core_req_op==IMPORT&&store_out_tag!=target_frame)quarantine();
                            else store_seen<=1;
                        end
                        if(core_rsp_valid)core_seen<=1;
                        if((store_seen||store_done)&&(core_seen||core_rsp_valid)&&
                            !(core_req_op==IMPORT&&store_out_tag!=target_frame))begin
                            if(core_req_op==EXPORT)begin core_req_op<=STEP;core_req_inputs<=next_inputs;end
                            else core_req_op<=COMMIT_IMPORT;
                            phase<=CORE_REQ;
                        end
                    end
                end
                CORE_WAIT:if(core_rsp_valid)begin
                    if(core_rsp_error||core_rsp_frame!=(core_req_op==STEP?working_frame+32'd1:target_frame))quarantine();
                    else begin
                        working_frame<=core_rsp_frame;
                        if(core_req_op==COMMIT_IMPORT)phase<=PREPARE;
                        else if(replaying&&core_rsp_frame!=end_frame)phase<=PREPARE;
                        else begin published_frame<=core_rsp_frame;publish<=1;done<=1;phase<=IDLE;end
                    end
                end
                PREPARE:begin next_inputs<=history[slot];core_req_op<=EXPORT;phase<=STORE_REQ;end
                FAULTED:phase<=FAULTED;
                default:quarantine();
            endcase
        end
    end
endmodule
