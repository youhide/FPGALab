`timescale 1ns/1ps
module selftest_tb;
    reg clk=0,reset=1;
    wire finished,passed,failed,bad_finished,bad_passed,bad_failed,stall_finished,stall_passed,stall_failed;
    wire[15:0] checked,restores,rejections,bad_checked,bad_restores,bad_rejections;
    wire[7:0] failure_index,bad_index,stall_index;
    wire[2:0] failure_code,bad_code,stall_code;
    wire[15:0] stall_checked,stall_restores,stall_rejections;
    wire[127:0] observed,expected,bad_observed,bad_expected,stall_observed,stall_expected;
    board_selftest good(clk,reset,finished,passed,failed,checked,restores,rejections,failure_index,failure_code,observed,expected);
    board_selftest #(.CORRUPT_INDEX(7)) bad(clk,reset,bad_finished,bad_passed,bad_failed,bad_checked,bad_restores,bad_rejections,bad_index,bad_code,bad_observed,bad_expected);
    board_selftest #(.STALL_INDEX(9)) stalled(clk,reset,stall_finished,stall_passed,stall_failed,stall_checked,stall_restores,stall_rejections,stall_index,stall_code,stall_observed,stall_expected);
    always #5 clk=~clk;
    integer ticks=0;
    initial begin
        repeat(3)@(negedge clk);reset=0;
        while(!finished||!bad_finished||!stall_finished)begin @(posedge clk);#1;ticks=ticks+1;if(ticks>30000)$fatal(1,"autonomous test timed out");end
        if(!passed||failed||!bad_failed||bad_passed||bad_index!=7||bad_checked!=7||bad_code!=1||bad_observed==bad_expected||!stall_failed||stall_passed||stall_index!=9||stall_code!=3||stall_checked!=9)
            $fatal(1,"self-test verdict or injected failure mismatch");
        if(checked!=196||restores!=24||rejections!=12||observed!==expected)$fatal(1,"self-test count mismatch checked=%d restores=%d rejects=%d",checked,restores,rejections);
        $display("PASS: %0d autonomous commands; %0d exact 16-byte restore checks; %0d expected rejections; %0d simulated clock edges; final %032h",checked,restores,rejections,ticks,observed);
        repeat(10)@(posedge clk);#1;
        if(!passed||!bad_failed||bad_index!=7)$fatal(1,"verdict not sticky");
        @(negedge clk);reset=1;repeat(2)@(negedge clk);reset=0;wait(finished);#1;
        if(!passed||checked!=196||restores!=24)$fatal(1,"self-test reset/re-run");
        $display("PASS: intentional oracle corruption failed at command 7; missing response timed out at command 9; sticky verdicts and reset re-run passed");
        $finish;
    end
    initial begin #10000000;$fatal(1,"timeout");end
endmodule
