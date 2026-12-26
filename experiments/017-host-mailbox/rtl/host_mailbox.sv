// Transport-independent, single-clock, 32-bit command mailbox.
// The CPU/host bus adapter is external. One request and one command outstanding.
// Writes to DOORBELL are idempotent by sequence; staging is frozen while busy.
module host_mailbox #(parameter logic[31:0] RESET_SEQUENCE=0)(
    input logic clk,reset,boot_ready,fault,
    input logic bus_valid,bus_write,
    input logic[5:0] bus_addr, // word address, not byte address
    input logic[31:0] bus_wdata,
    output wire bus_ready,
    output logic bus_rsp_valid,bus_rsp_error,
    output logic[31:0] bus_rdata,
    input logic bus_rsp_ready,
    output wire host_valid,
    output wire[1:0] host_op,p1,p2,
    output wire[31:0] correction_frame,
    output wire correction_player,
    output wire[1:0] correction_input,
    input logic host_ready,host_done,host_rejected,
    output wire confirm_valid,
    output wire[31:0] confirm_frame,
    input logic confirm_ready,confirm_done,confirm_rejected,
    output wire render_start,
    input logic render_allowed,render_ready,
    input logic[255:0] published_regs,
    input logic[31:0] confirmed_next
);
    localparam STATUS=0,EXPECTED=1,COMPLETED=2,OPCODE=3,ARG=4,FRAME=5,
        DOORBELL=6,CONFIRMED=7,REG_BASE=8,REG_LAST=15;
    localparam STEP=1,CORRECT=2,CONFIRM=3,RENDER=4;
    localparam IDLE=0,ISSUE_HOST=1,WAIT_HOST=2,ISSUE_CONFIRM=3,WAIT_CONFIRM=4,ISSUE_RENDER=5;
    localparam [7:0] OK=0,REJECTED=1,FAULTED=2,INVALID_OP=3,RENDER_BLOCKED=4;
    logic[2:0] phase;
    logic[31:0] opcode,argument,frame,expected_seq,completed_seq;
    logic[31:0] active_seq,active_arg,active_frame,snapshot_confirmed;
    logic[2:0] active_op;
    logic[7:0] last_code;
    logic last_valid;
    logic[255:0] snapshot;
    wire busy=phase!=IDLE;
    assign bus_ready=!bus_rsp_valid&&!reset;
    assign host_valid=phase==ISSUE_HOST&&!fault&&!reset;
    assign host_op=active_op[1:0];
    assign p1=active_arg[1:0];
    assign p2=active_arg[3:2];
    assign correction_player=active_arg[2];
    assign correction_input=active_arg[1:0];
    assign correction_frame=active_frame;
    assign confirm_frame=active_frame;
    assign confirm_valid=phase==ISSUE_CONFIRM&&!fault&&!reset;
    assign render_start=phase==ISSUE_RENDER&&render_ready&&render_allowed&&!fault&&!reset;

    task automatic complete(input[7:0] code,input[31:0] seq);
        begin
            completed_seq<=seq;expected_seq<=seq+32'd1;last_valid<=1;
            last_code<=code;snapshot<=published_regs;snapshot_confirmed<=confirmed_next;
            phase<=IDLE;
        end
    endtask
    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;opcode<=0;argument<=0;frame<=0;expected_seq<=RESET_SEQUENCE;completed_seq<=0;
            active_seq<=0;active_op<=0;active_arg<=0;active_frame<=0;
            snapshot<=0;snapshot_confirmed<=0;last_code<=0;last_valid<=0;
            bus_rsp_valid<=0;bus_rsp_error<=0;bus_rdata<=0;
        end else begin
            if(bus_rsp_valid&&bus_rsp_ready)bus_rsp_valid<=0;
            if(bus_valid&&bus_ready)begin
                bus_rsp_valid<=1;bus_rsp_error<=0;bus_rdata<=0;
                if(bus_write)begin
                    case(bus_addr)
                        OPCODE:if(!busy)opcode<=bus_wdata;else bus_rsp_error<=1;
                        ARG:if(!busy)argument<=bus_wdata;else bus_rsp_error<=1;
                        FRAME:if(!busy)frame<=bus_wdata;else bus_rsp_error<=1;
                        DOORBELL:begin
                            // Retrying an accepted in-flight or immediately preceding sequence
                            // never re-executes it. No sequence is consumed by a bus rejection.
                            if((busy&&bus_wdata==active_seq)||(!busy&&last_valid&&bus_wdata==completed_seq))begin end
                            else if(busy||!boot_ready||bus_wdata!=expected_seq)bus_rsp_error<=1;
                            else if(fault)complete(FAULTED,bus_wdata);
                            else if(opcode==STEP||opcode==CORRECT||opcode==CONFIRM||opcode==RENDER)begin
                                // Refuse reserved input bits to keep malformed commands explicit.
                                if((opcode==STEP&&argument[31:4]!=0)||(opcode==CORRECT&&argument[31:3]!=0))complete(INVALID_OP,bus_wdata);
                                else begin
                                    active_seq<=bus_wdata;active_op<=opcode[2:0];active_arg<=argument;active_frame<=frame;
                                    case(opcode)
                                        STEP,CORRECT:phase<=ISSUE_HOST;
                                        CONFIRM:phase<=ISSUE_CONFIRM;
                                        RENDER:phase<=ISSUE_RENDER;
                                        default:phase<=IDLE;
                                    endcase
                                end
                            end else complete(INVALID_OP,bus_wdata);
                        end
                        default:bus_rsp_error<=1;
                    endcase
                end else begin
                    case(bus_addr)
                        STATUS:bus_rdata<={16'd0,last_code,4'd0,fault,last_valid,boot_ready,busy};
                        EXPECTED:bus_rdata<=expected_seq;
                        COMPLETED:bus_rdata<=completed_seq;
                        OPCODE:bus_rdata<=opcode;
                        ARG:bus_rdata<=argument;
                        FRAME:bus_rdata<=frame;
                        CONFIRMED:bus_rdata<=snapshot_confirmed;
                        default:if(bus_addr>=REG_BASE&&bus_addr<=REG_LAST)
                            bus_rdata<=snapshot[(bus_addr-REG_BASE)*32+:32];
                        else bus_rsp_error<=1;
                    endcase
                end
            end
            case(phase)
                ISSUE_HOST:if(fault)complete(FAULTED,active_seq);else if(host_ready)phase<=WAIT_HOST;
                WAIT_HOST:if(fault)complete(FAULTED,active_seq);else if(host_done)complete(host_rejected?REJECTED:OK,active_seq);
                ISSUE_CONFIRM:if(fault)complete(FAULTED,active_seq);else if(confirm_ready)phase<=WAIT_CONFIRM;
                WAIT_CONFIRM:if(fault)complete(FAULTED,active_seq);else if(confirm_done)complete(confirm_rejected?REJECTED:OK,active_seq);
                ISSUE_RENDER:if(fault)complete(FAULTED,active_seq);else if(!render_allowed)complete(RENDER_BLOCKED,active_seq);
                    else if(render_ready)complete(OK,active_seq);
                default:begin end
            endcase
        end
    end
endmodule
