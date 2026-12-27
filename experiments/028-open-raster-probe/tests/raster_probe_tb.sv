`timescale 1ns/1ps
module raster_probe_tb;
    reg clock=0,reset_n=0;
    reg [3:0] select=0;
    wire[7:0] led, registered_led;
    raster_probe dut(clock,reset_n,select,led);
    raster_registered registered(clock,reset_n,select,registered_led);
    reg [317:0] prior;
    integer snapshots=0;
    wire [317:0] current = {dut.core.finished,dut.core.passed,dut.core.failed,dut.core.checked,dut.core.restores,dut.core.rejections,dut.core.failure_index,dut.core.failure_code,dut.core.observed,dut.core.expected};
    wire [317:0] captured = {registered.vf,registered.vp,registered.vfail,registered.vc,registered.vr,registered.vj,registered.vi,registered.ve,registered.vo,registered.vx};
    always @(posedge clock) begin
        if(reset_n && snapshots < 2000) begin
            prior = current;
            #1;
            if(captured !== prior) $fatal(1,"registered telemetry is not a one-clock snapshot");
            snapshots=snapshots+1;
        end
    end
    always #25 clock=~clock;
    integer samples=0,checks=0;
    reg saw_color=0,saw_pass=0,saw_active=0,saw_blank=0;
    task check_mux;
        integer s;
        reg [7:0] expected;
        begin
            @(negedge clock);
            for(s=0;s<16;s=s+1) begin
                select=s[3:0];
                #1;
                case(s)
                  0: expected=dut.rgb[23:16];
                  1: expected=dut.rgb[15:8];
                  2: expected=dut.rgb[7:0];
                  3: expected=dut.x[7:0];
                  4: expected=dut.y[7:0];
                  5: expected={4'b0,dut.x[9:8],dut.y[9:8]};
                  6: expected={1'b0,dut.failed,dut.passed,dut.finished,dut.active_video,dut.ce_pixel,dut.hsync,dut.vsync};
                  default: expected=0;
                endcase
                if({registered.x,registered.y,registered.ce_pixel,registered.active_video,registered.hsync,registered.vsync} !== {dut.x,dut.y,dut.ce_pixel,dut.active_video,dut.hsync,dut.vsync}) $fatal(1,"raster timing changed");
                if(dut.passed && registered.vp && registered_led!==expected) $fatal(1,"settled registered mux mismatch");
                if(led!==expected) $fatal(1,"select %0d mismatch at %0d,%0d",s,dut.x,dut.y);
                checks=checks+1;
            end
            samples=samples+1;
            if(dut.rgb!=0) saw_color=1;
            if(dut.passed) saw_pass=1;
            if(dut.active_video) saw_active=1; else saw_blank=1;
            if(dut.failed) $fatal(1,"diagnostic failed");
        end
    endtask
    integer i;
    initial begin
        repeat(4) @(negedge clock); reset_n=1;
        for(i=0;i<1024;i=i+1) begin
            repeat(907) @(negedge clock); check_mux();
        end
        if(!saw_color||!saw_pass||!saw_active||!saw_blank) $fatal(1,"insufficient raster coverage");
        if(dut.core.diagnostic.checked_count!=196 || dut.core.diagnostic.restore_count!=24 ||
           dut.core.diagnostic.rejection_count!=12) $fatal(1,"diagnostic counters altered");
        $display("PASS: %0d raster observation samples, %0d exact mux selections; %0d one-clock snapshots; settled registered mux and raster timing matched",samples,checks,snapshots);
        $finish;
    end
endmodule
