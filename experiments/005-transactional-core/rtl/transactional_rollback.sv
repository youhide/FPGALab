// Variable-latency checkpoint/step interface for a synchronous core.
// No bounded cycle assumption: requests are held to acceptance; responses
// complete operations. Reset is shared between engine and attached core.
module transactional_rollback #(
    parameter integer STATE_BITS=128,
    parameter integer WINDOW_BITS=5,
    parameter logic [STATE_BITS-1:0] RESET_CHECKPOINT=0
)(
    input logic clk,reset,
    input logic valid,
    input logic [1:0] op,p1,p2,
    input logic [31:0] correction_frame,
    input logic correction_player,
    input logic [1:0] correction_input,
    output wire ready,
    output logic done,rejected,fault,
    output logic [STATE_BITS-1:0] published_state,
    output wire req_valid,
    input logic req_ready,
    output logic req_restore,
    output logic [3:0] req_inputs,
    output logic [STATE_BITS-1:0] req_checkpoint,
    input logic rsp_valid,
    output wire rsp_ready,
    input logic [STATE_BITS-1:0] rsp_checkpoint
);
    localparam integer WINDOW=1<<WINDOW_BITS;
    localparam [2:0] IDLE=0,ISSUE=1,WAIT_RESULT=2,PREPARE=3,FAULTED=4;
    logic [2:0] phase;
    logic [STATE_BITS-1:0] history [0:WINDOW-1];
    logic [3:0] inputs [0:WINDOW-1];
    logic [WINDOW-1:0] occupied;
    logic [STATE_BITS-1:0] working;
    logic [31:0] end_frame,expected_frame;
    logic replaying;
    wire [WINDOW_BITS-1:0] write_slot=working[WINDOW_BITS-1:0];
    wire [WINDOW_BITS-1:0] correction_slot=correction_frame[WINDOW_BITS-1:0];
    wire [31:0] age=published_state[31:0]-correction_frame;
    assign ready=(phase==IDLE)&&!reset;
    assign req_valid=(phase==ISSUE)&&!reset;
    assign rsp_ready=(phase==WAIT_RESULT)&&!reset;

    always @(posedge clk) begin
        if(reset) begin
            phase<=IDLE;occupied<=0;working<=RESET_CHECKPOINT;
            published_state<=RESET_CHECKPOINT;done<=0;rejected<=0;fault<=0;
            req_restore<=0;req_inputs<=0;req_checkpoint<=0;
            end_frame<=0;expected_frame<=0;replaying<=0;
        end else begin
            done<=0;rejected<=0;
            case(phase)
                IDLE: if(valid) begin
                    if(op==1) begin
                        history[write_slot]<=working;
                        inputs[write_slot]<={p2,p1};
                        occupied[write_slot]<=1;
                        req_restore<=0;req_inputs<={p2,p1};req_checkpoint<=0;
                        expected_frame<=working[31:0]+32'd1;
                        replaying<=0;phase<=ISSUE;
                    end else if(op==2 && age>=1 && age<=WINDOW &&
                        occupied[correction_slot] && history[correction_slot][31:0]==correction_frame) begin
                        if(correction_player) inputs[correction_slot][3:2]<=correction_input;
                        else inputs[correction_slot][1:0]<=correction_input;
                        req_restore<=1;req_checkpoint<=history[correction_slot];req_inputs<=0;
                        expected_frame<=correction_frame;
                        end_frame<=published_state[31:0];
                        replaying<=1;phase<=ISSUE;
                    end else begin done<=1;rejected<=1;end
                end
                ISSUE: if(req_ready) phase<=WAIT_RESULT;
                WAIT_RESULT: if(rsp_valid) begin
                    if(rsp_checkpoint[31:0]!=expected_frame ||
                        (req_restore && rsp_checkpoint!=req_checkpoint)) begin
                        // The attached core no longer satisfies the contract.
                        // Freeze published state and fail closed until reset.
                        fault<=1;done<=1;rejected<=1;phase<=FAULTED;
                    end else begin
                        working<=rsp_checkpoint;
                        if(!replaying) begin published_state<=rsp_checkpoint;done<=1;phase<=IDLE;end
                        else phase<=PREPARE;
                    end
                end
                PREPARE: begin
                    if(working[31:0]==end_frame) begin
                        published_state<=working;done<=1;phase<=IDLE;
                    end else begin
                        history[write_slot]<=working;
                        req_restore<=0;req_inputs<=inputs[write_slot];req_checkpoint<=0;
                        expected_frame<=working[31:0]+32'd1;phase<=ISSUE;
                    end
                end
                FAULTED: phase<=FAULTED;
                default: begin fault<=1;phase<=FAULTED;end
            endcase
        end
    end
endmodule
