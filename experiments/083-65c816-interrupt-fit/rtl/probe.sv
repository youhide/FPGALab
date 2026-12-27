// Autonomous offline diagnostic; no HPS, HDMI or physical qualification.
module probe816 #(parameter BAD_ORACLE=0)(
    input wire clock,reset_n,
    output wire pass_led,fail_led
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
    logic [15:0] expected_sum;
    logic [19:0] watchdog;
    logic [15:0] commands;
    wire ready,boot,done,rejected,fault,publish;
    wire [159:0] state;
    wire [31:0] memory_frame,retained_floor;
    wire [3:0] pages;
    // First predict all remote events absent. Later replace each slot with
    // a distinct fixed input, exercising no event, IRQ, NMI and both.
    wire [1:0] in1=(kind==FORWARD)?slot+2'd1:2'b0;
    wire [1:0] fix_value=slot+2'd2;
    wire [1:0] op=kind==CORRECT?2'd2:2'd1;
    wire [31:0] fix_frame={27'b0,group,2'b0}+{30'b0,slot};
    function automatic [15:0] event_sum(input [1:0] pending);
        event_sum={10'b0,pending,4'b0};
    endfunction
    wire [127:0] expect_cpu=128'h000400008000000001ff000000000000|
        (128'(expected_pending)<<126)|
        (128'(expected_frame[15:0])<<16)|128'(expected_sum);
    console816 dut(clock,reset,phase==SEND,op,in1,2'b0,fix_frame,confirmed_next,
        1'b1,fix_value,boot,ready,done,rejected,fault,publish,state,memory_frame,retained_floor,pages);
    assign pass_led=phase==PASS;assign fail_led=phase==FAIL;
    always @(posedge clock)begin
        if(reset)begin
            phase<=BOOT;kind<=FORWARD;slot<=0;group<=0;confirmed_next<=0;
            expected_frame<=0;expected_pending<=0;
            expected_sum<=BAD_ORACLE?16'hc801:16'hc800;watchdog<=0;commands<=0;
        end else if(phase!=PASS&&phase!=FAIL)begin
            watchdog<=watchdog+1;
            if(watchdog==20'hfffff||fault)phase<=FAIL;
            else case(phase)
                BOOT:if(ready)phase<=SEND;
                SEND:if(ready)begin
                    commands<=commands+1;
                    if(kind==FORWARD||kind==READBACK)begin
                        expected_frame<=expected_frame+1;
                        expected_sum<=expected_sum+{14'b0,in1}+event_sum(expected_pending);
                        expected_pending<=0;
                    end else if(kind==CORRECT)begin
                        // The corrected slot contributes four times its
                        // input. The next frame consumes the event if
                        // already executed; otherwise it remains pending.
                        expected_sum<=expected_sum+{12'b0,fix_value,2'b0}+
                            (slot==3?16'd0:event_sum(fix_value));
                        if(slot==3)expected_pending<=fix_value;
                    end
                    phase<=WAIT_RESULT;
                end
                WAIT_RESULT:if(done)begin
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
                    READBACK:phase<=PASS;
                endcase
                default:phase<=FAIL;
            endcase
        end
    end
endmodule
