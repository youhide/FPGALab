`timescale 1ns/1ps
// In simulation, directly observe the new command boundary, not only its output.
module command_boundary_monitor;
    wire clk=console_selftest_tb.clk;
    wire reset=console_selftest_tb.reset;
    wire [2:0] phase=console_selftest_tb.dut.phase;
    wire [42:0] fields={console_selftest_tb.dut.operation,console_selftest_tb.dut.a,
        console_selftest_tb.dut.b,console_selftest_tb.dut.buttons,console_selftest_tb.dut.target,
        console_selftest_tb.dut.player,console_selftest_tb.dut.confirmation,console_selftest_tb.dut.expect_rejection};
    reg [2:0] previous_phase=0;
    reg [42:0] previous_fields=0;
    integer captured=0,stable_cycles=0;
    always @(negedge clk) begin
        if(reset)begin previous_phase=0;previous_fields=0;end
        else begin
            if(phase==1&&previous_phase==7)captured=captured+1;
            if((phase==1&&previous_phase==1)||(phase==2&&(previous_phase==1||previous_phase==2)))begin
                if(fields!==previous_fields)$fatal(1,"command changed in ISSUE/WAIT");
                stable_cycles=stable_cycles+1;
            end
            if(phase==1&&previous_phase!=7&&previous_phase!=1)$fatal(1,"ISSUE without PREPARE");
            previous_phase=phase;previous_fields=fields;
        end
    end
    final begin
        if(captured!=50||stable_cycles<50)$fatal(1,"incomplete registered command coverage: %0d",captured);
        $display("PASS: %0d registered command captures, %0d stable ISSUE/WAIT cycles",captured,stable_cycles);
    end
endmodule
