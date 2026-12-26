`timescale 1ns/1ps
module rally_tb;
    reg clk = 0, reset = 0, step = 0, restore = 0;
    reg [1:0] p1 = 0, p2 = 0;
    reg [127:0] checkpoint = 0;
    wire [127:0] state;
    reg [127:0] expected;
    integer file, rc, op, a, b, count = 0;
    reg [4095:0] vector_path;
    rally dut(clk, reset, step, restore, p1, p2, checkpoint, state);
    always #5 clk = ~clk;
    initial begin
        if (!$value$plusargs("vectors=%s", vector_path)) $fatal(1, "missing vectors path");
        file = $fopen(vector_path, "r");
        if (file == 0) $fatal(1, "cannot open vectors");
        while (!$feof(file)) begin
            @(negedge clk);
            rc = $fscanf(file, "%d %d %d %h %h\n", op, a, b, checkpoint, expected);
            if (rc != 5) $fatal(1, "malformed vector at %d", count);
            reset = op == 0;
            step = op == 1;
            restore = op == 2;
            p1 = a[1:0];
            p2 = b[1:0];
            @(posedge clk); #1;
            if (state !== expected)
                $fatal(1, "vector %d: got %h, expected %h", count, state, expected);
            count = count + 1;
        end
        @(negedge clk);
        // Restore must not accept noncanonical reserved bits.
        expected = state; checkpoint = state | (128'd1 << 127);
        reset = 0; step = 0; restore = 1;
        @(posedge clk); #1;
        if (state !== expected) $fatal(1, "invalid checkpoint changed state");
        $fclose(file);
        $display("PASS: %0d cross-implementation vectors + invalid checkpoint guard", count);
        $finish;
    end
endmodule
