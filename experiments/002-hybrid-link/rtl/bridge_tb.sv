`timescale 1ns/1ps
// Simulation bridge: a host sends reset/step/restore commands on stdin.
// This harness is not a synthesizable platform adapter.
module bridge_tb;
    reg clk = 0, reset = 0, step = 0, restore = 0;
    reg [1:0] p1 = 0, p2 = 0;
    reg [127:0] checkpoint = 0;
    wire [127:0] state;
    integer op, a, b, rc;
    rally dut(clk, reset, step, restore, p1, p2, checkpoint, state);
    always #5 clk = ~clk;
    initial begin
        forever begin
            @(negedge clk);
            rc = $fscanf(32'h80000000, "%d %d %d %h", op, a, b, checkpoint);
            if (rc == -1) $finish;
            if (rc != 4) $fatal(1, "invalid command");
            if (op == 9) $finish;
            reset = op == 0;
            step = op == 1;
            restore = op == 2;
            p1 = a[1:0];
            p2 = b[1:0];
            @(posedge clk); #1;
            $display("%032x", state);
            $fflush();
        end
    end
endmodule
