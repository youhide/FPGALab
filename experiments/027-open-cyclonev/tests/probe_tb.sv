module probe_tb;
    reg clock=0,reset_n=0;
    wire led, pass_led, fail_led;
    blink counter(.clock(clock),.led(led));
    selftest_probe probe(.clock(clock),.reset_n(reset_n),.pass_led(pass_led),.fail_led(fail_led));
    always #5 clock=~clock;
    integer edges=0;
    task run_test;
        begin
            @(negedge clock); reset_n=0;
            repeat(4) @(negedge clock);
            if(pass_led || fail_led) $fatal(1,"reset did not clear verdict");
            reset_n=1;
            repeat(2000) @(negedge clock);
            if(!pass_led || fail_led || probe.core.checked_count!=196 ||
                probe.core.restore_count!=24 || probe.core.rejection_count!=12 ||
                probe.core.observed!==128'h000000000000010314102606000000a0)
                $fatal(1,"wrapper failed to expose exact self-test verdict");
        end
    endtask
    always @(negedge clock) begin
        edges=edges+1;
        if(led !== ((edges & 32768)!=0)) $fatal(1,"counter mismatch at %0d",edges);
    end
    initial begin
        run_test();
        run_test();
        repeat(65536) @(negedge clock);
        $display("PASS: wrapper completed two reset-separated 196-command self-tests; 24 restores, 12 rejections each; %0d counter edges checked", edges);
        $finish;
    end
endmodule
