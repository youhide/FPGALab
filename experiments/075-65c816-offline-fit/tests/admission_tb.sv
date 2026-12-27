module admission_tb;
    logic clk=0,system_reset=1,valid=0;
    logic [1:0] op=1,p1=1,p2=0,correction_input=0;
    logic [31:0] correction_frame=0,confirmed_next=0;
    logic correction_player=1;
    wire boot_ready,host_ready,done,rejected,fault,publish;
    wire [159:0] published_regs;
    wire [31:0] memory_frame,retained_floor;
    wire [3:0] allocated_pages;
    console816 dut(.*);
    always #5 clk=~clk;
    initial begin
        #1000000;$fatal(1,"admission watchdog");
    end
    initial begin
        repeat(2)@(negedge clk);system_reset=0;
        wait(host_ready);@(negedge clk);valid=1;
        @(negedge clk);valid=0;
        // The complete command has already been captured but controller
        // dispatch has not happened. Change every external field.
        op=2;p1=3;p2=3;correction_frame=32'hdeadbeef;correction_input=3;
        confirmed_next=32'hffffffff;correction_player=0;
        wait(done);@(negedge clk);
        if(fault||rejected||!publish||memory_frame!=1||retained_floor!=0||
            published_regs[47:32]!==16'hc801||published_regs[31:0]!==1)
            $fatal(1,"external command mutated in-flight admission");
        wait(host_ready);@(negedge clk);op=1;valid=1;
        @(negedge clk);valid=0;
        wait(done);@(negedge clk);
        if(fault||!rejected||publish||memory_frame!=1||published_regs[47:32]!==16'hc801)
            $fatal(1,"invalid confirmation floor accepted");
        $display("PASS captured command and floor remain immutable; invalid next floor rejected");
        $finish;
    end
endmodule
