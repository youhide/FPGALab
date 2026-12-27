module tb;
    logic clock=0,reset_n=0;
    wire pass_led,fail_led,bad_pass,bad_fail;
    probe816 good(clock,reset_n,pass_led,fail_led);
    probe816 #(.BAD_ORACLE(1)) bad(clock,reset_n,bad_pass,bad_fail);
    always #5 clock=~clock;
    integer pass,cycles;
    initial begin
        for(pass=0;pass<2;pass=pass+1)begin
            reset_n=0;repeat(4)@(negedge clock);reset_n=1;
            cycles=0;
            while(!pass_led&&!fail_led)begin
                @(negedge clock);cycles=cycles+1;
                if(cycles>1048600)$fatal(1,"probe timeout");
            end
            if(fail_led||!pass_led||!bad_fail||bad_pass||good.commands!=73||
                good.expected_frame!=33||good.dut.mem.ram[2048]!==32'hbbcdc710)
                $fatal(1,"probe mismatch pass=%b fail=%b bad=%b/%b commands=%d expected_frame=%d sum=%h RAM=%h state=%h expect=%h pages=%d",
                    pass_led,fail_led,bad_pass,bad_fail,good.commands,good.expected_frame,good.expected_sum,good.dut.mem.ram[2048],good.state,{good.expect_cpu,good.expected_frame},good.pages);
            repeat(100)@(negedge clock);
            if(!pass_led||fail_led||bad_pass||!bad_fail)$fatal(1,"verdict not sticky");
            $display("PASS probe run %0d: %0d clocks, %0d commands, frame %0d, sum %h, bad oracle refused",pass,cycles,good.commands,good.expected_frame,good.expected_sum);
        end
        $finish;
    end
endmodule
