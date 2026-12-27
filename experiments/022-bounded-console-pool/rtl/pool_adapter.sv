// Adapt the existing two-bit hybrid rollback command interface to the shared pool.
// Retire confirmed history before begin/rewind. Enforce one bound on writes per
// logical frame; provision at least WINDOW*MAX_WRITES pages. Any violated bound
// or unexpected memory error faults closed, rather than exposing partial replay.
module pool_adapter #(
    parameter integer MAX_WRITES=1
)(
    input logic clk,reset,valid,
    input logic[1:0] op,
    input logic[11:0] address,
    input logic[31:0] data,target,confirmed_next,
    output wire ready,
    output logic done,rejected,fault,
    input logic[31:0] pool_floor,
    output wire pool_valid,
    output wire[2:0] pool_op,
    output wire[11:0] pool_address,
    output wire[31:0] pool_data,pool_target,
    input logic pool_ready,pool_done,pool_rejected,pool_fault,pool_full
);
    localparam [2:0] IDLE=0,RELEASE_REQ=1,RELEASE_WAIT=2,ISSUE=3,WAIT_RESPONSE=4,FAULTED=5;
    logic[2:0] phase;
    logic[1:0] held_op;
    logic[11:0] held_address;
    logic[31:0] held_data,held_target,held_floor;
    logic[$clog2(MAX_WRITES+1)-1:0] writes;
    assign ready=phase==IDLE&&!fault&&!reset;
    assign pool_valid=(phase==ISSUE||phase==RELEASE_REQ)&&!reset;
    assign pool_op=phase==RELEASE_REQ?3'd5:{1'b0,held_op};
    assign pool_address=held_address;
    assign pool_data=held_data;
    assign pool_target=phase==RELEASE_REQ?held_floor:held_target;
    task automatic fail_closed;
        begin fault<=1;done<=1;rejected<=1;phase<=FAULTED;end
    endtask
    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;held_op<=0;held_address<=0;held_data<=0;held_target<=0;held_floor<=0;
            writes<=0;done<=0;rejected<=0;fault<=0;
        end else begin
            done<=0;rejected<=0;
            case(phase)
                IDLE:if(valid)begin
                    if(op==1&&32'(writes)>=MAX_WRITES)fail_closed();
                    else begin
                        held_op<=op;held_address<=address;held_data<=data;held_target<=target;held_floor<=confirmed_next;
                        if((op==0||op==3)&&confirmed_next!=pool_floor)phase<=RELEASE_REQ;
                        else phase<=ISSUE;
                    end
                end
                RELEASE_REQ:if(pool_ready)phase<=RELEASE_WAIT;
                RELEASE_WAIT:if(pool_done)begin
                    if(pool_fault||pool_rejected||pool_full||pool_floor!=held_floor)fail_closed();
                    else phase<=ISSUE;
                end
                ISSUE:if(pool_ready)phase<=WAIT_RESPONSE;
                WAIT_RESPONSE:if(pool_done)begin
                    if(pool_fault||pool_rejected||pool_full)fail_closed();
                    else begin
                        if(held_op==0)writes<=0;
                        else if(held_op==1)writes<=writes+1'b1;
                        phase<=IDLE;done<=1;
                    end
                end
                default:phase<=FAULTED;
            endcase
        end
    end
endmodule
