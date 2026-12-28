// Board-facing version of Study 098 autonomous diagnostic; only explicit telemetry added.
// No direct HPS or external memory access; no physical qualification.
module probe816_board #(parameter BAD_ORACLE=0)(
    input wire clock,reset_n,
    output wire pass_led,fail_led,
    output wire [15:0] command_count,
    output logic [15:0] correction_count,rejection_count,publication_count,
    output wire [159:0] observed_state,expected_state
);
    (* async_reg="true" *) logic [1:0] reset_sync;
    always @(posedge clock or negedge reset_n)
        if(!reset_n)reset_sync<=2'b11;else reset_sync<={reset_sync[0],1'b0};
    wire reset=reset_sync[1];
    localparam [2:0] BOOT=0,SEND=1,WAIT_RESULT=2,NEXT=3,PASS=4,FAIL=5;
    localparam [1:0] FORWARD=0,FULL=1,CORRECT=2,READBACK=3;
    logic [2:0] phase,group;
    logic [1:0] kind,slot,expected_pending;
    logic [31:0] confirmed_next,expected_frame;
    logic [15:0] expected_sum,expected_t0,expected_t1;
    logic readback_second;
    logic [19:0] watchdog;
    logic [15:0] commands;
    wire ready,boot,done,rejected,fault,publish;
    wire [159:0] state;
    wire [31:0] memory_frame,retained_floor;
    wire [3:0] pages;
    // First predict all remote events absent. Later replace each slot with
    // a distinct fixed input, exercising no event, IRQ, NMI and both.
    wire [1:0] in1=(kind==FORWARD)?slot+2'd1:2'b0;
    wire [1:0] in2=(kind==READBACK&&readback_second)?2'd1:2'd0;
    wire [1:0] fix_value=slot+2'd2;
    wire [1:0] corrected_local=slot+2'd1;
    wire [15:0] fix_add={12'b0,fix_value,2'b0};
    wire [15:0] t0_after=fix_value[0]?expected_t0-{14'b0,corrected_local}:expected_t0+fix_add;
    wire [15:0] t1_after=fix_value[0]?expected_t1+{14'b0,corrected_local}+fix_add:expected_t1;
    wire [1:0] op=kind==CORRECT?2'd2:2'd1;
    wire [31:0] fix_frame={27'b0,group,2'b0}+{30'b0,slot};
    wire [15:0] expected_rmw=16'haee4+expected_frame[15:0];
    wire [127:0] expect_cpu=128'h000400008000200001ff000000000000|
        (128'(expected_pending)<<126)|(128'(expected_rmw)<<32)|
        (128'(expected_frame[15:0])<<16)|128'(expected_sum);
    console816 dut(clock,reset,phase==SEND,op,in1,in2,fix_frame,confirmed_next,
        1'b1,fix_value,boot,ready,done,rejected,fault,publish,state,memory_frame,retained_floor,pages);
    assign pass_led=phase==PASS;assign fail_led=phase==FAIL;
    assign command_count=commands;
    assign observed_state=state;
    assign expected_state={expect_cpu,expected_frame};
    always @(posedge clock)begin
        if(reset)begin
            phase<=BOOT;kind<=FORWARD;slot<=0;group<=0;confirmed_next<=0;
            expected_frame<=0;expected_pending<=0;
            expected_t0<=BAD_ORACLE?16'hbb73:16'hbb72;expected_t1<=16'h352b;
            expected_sum<=0;readback_second<=0;watchdog<=0;commands<=0;
            correction_count<=0;rejection_count<=0;publication_count<=0;
        end else if(phase!=PASS&&phase!=FAIL)begin
            watchdog<=watchdog+1;
            if(watchdog==20'hfffff||fault)phase<=FAIL;
            else case(phase)
                BOOT:if(ready)phase<=SEND;
                SEND:if(ready)begin
                    commands<=commands+1;
                    if(kind==FORWARD||kind==READBACK)begin
                        expected_frame<=expected_frame+1;
                        if(in2[0])begin
                            expected_t1<=expected_t1+16'd4;
                            expected_sum<=expected_t1+16'd4;
                        end else begin
                            expected_t0<=expected_t0+{14'b0,in1};
                            expected_sum<=expected_t0+{14'b0,in1};
                        end
                        expected_pending<=in2;
                    end else if(kind==CORRECT)begin
                        // Removing the old direct prediction changes
                        // which word receives the input. A correction
                        // can rewrite the *address*, not just the value.
                        expected_t0<=t0_after;expected_t1<=t1_after;
                        expected_sum<=(slot==3&&fix_value[0])?t1_after:t0_after;
                        if(slot==3)expected_pending<=fix_value;
                    end
                    phase<=WAIT_RESULT;
                end
                WAIT_RESULT:if(done)begin
                    if(rejected)rejection_count<=rejection_count+16'd1;
                    if(publish)publication_count<=publication_count+16'd1;
                    if(kind==CORRECT&&publish&&!rejected)correction_count<=correction_count+16'd1;
                    if(rejected!=(kind==FULL)||publish==(kind==FULL)||
                        state!=={expect_cpu,expected_frame}||memory_frame!=expected_frame||pages>8)
                        phase<=FAIL;
                    else phase<=NEXT;
                end
                NEXT:case(kind)
                    FORWARD:if(slot==3)begin kind<=FULL;slot<=0;phase<=SEND;end
                        else begin slot<=slot+1;phase<=SEND;end
                    FULL:begin kind<=CORRECT;slot<=0;phase<=SEND;end
                    CORRECT:if(slot==3)begin
                        confirmed_next<=expected_frame;slot<=0;
                        if(group==7)kind<=READBACK;
                        else begin group<=group+1;kind<=FORWARD;end
                        phase<=SEND;
                    end else begin slot<=slot+1;phase<=SEND;end
                    READBACK:if(readback_second)begin
                        if(commands==74&&correction_count==32&&rejection_count==8&&publication_count==66)
                            phase<=PASS;
                        else phase<=FAIL;
                    end else begin readback_second<=1;confirmed_next<=expected_frame;phase<=SEND;end
                endcase
                default:phase<=FAIL;
            endcase
        end
    end
endmodule
