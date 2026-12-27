// Offline routing probe only; no board programming is part of the test.
module selftest_probe(input wire clock, input wire reset_n, output wire pass_led, fail_led);
    board_selftest core(.clk(clock),.reset(!reset_n),.finished(),.passed(pass_led),.failed(fail_led),
        .checked_count(),.restore_count(),.rejection_count(),.failure_index(),.failure_code(),.observed(),.expected());
endmodule
