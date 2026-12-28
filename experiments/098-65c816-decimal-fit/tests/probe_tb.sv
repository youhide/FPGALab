module tb;
    logic clock=0,reset_n=0;
    wire pass_led,fail_led,bad_pass,bad_fail;
    probe816 good(clock,reset_n,pass_led,fail_led);
    probe816 #(.BAD_ORACLE(1)) bad(clock,reset_n,bad_pass,bad_fail);
    always #5 clock=~clock;
    integer pass,cycles,irqs,nmis,published,rejected,decimal_checks;
    logic [159:0] prior_state;
    always @(posedge clock) begin
        if(good.reset)begin
            irqs<=0;nmis<=0;published<=0;rejected<=0;decimal_checks<=0;prior_state<=160'b0;
        end else begin
            if(good.dut.core.cpu_done&&good.dut.core.cpu.opcode==8'h69&&good.dut.core.checkpoint[115])begin
                if(good.dut.core.checkpoint[15:0]!==16'h2000)$fatal(1,"decimal address setup wrong");
                decimal_checks<=decimal_checks+1;
            end
            if(good.dut.core.interrupt_accepted==1)irqs<=irqs+1;
            if(good.dut.core.interrupt_accepted==2)nmis<=nmis+1;
            if(good.publish)begin
                if(!good.done||good.rejected)$fatal(1,"uncommitted publication");
                published<=published+1;
            end
            if(good.done&&good.rejected)rejected<=rejected+1;
            if(good.boot&&good.phase==2&&!good.publish&&good.state!==prior_state)
                $fatal(1,"speculative state escaped");
            prior_state<=good.state;
        end
    end
    initial begin
        for(pass=0;pass<2;pass=pass+1)begin
            reset_n=0;repeat(4)@(negedge clock);reset_n=1;
            cycles=0;
            while(!pass_led&&!fail_led)begin
                @(negedge clock);cycles=cycles+1;
                if(cycles>1048600)$fatal(1,"probe timeout");
            end
            if(fail_led||!pass_led||!bad_fail||bad_pass||good.commands!=74||
                good.expected_frame!=34||decimal_checks!=114||good.dut.mem.ram[2048]!==32'hbbcdcb00||good.dut.mem.ram[2049]!==32'h5a05200c||good.dut.mem.ram[2050]!==32'hf83cbbd2||good.dut.mem.ram[2051]!==32'h967435bf||good.dut.mem.ram[2052]!==32'h34abaf06||good.dut.mem.ram[127]!==32'h00800100||published!=66||rejected!=8||irqs!=31||nmis!=32||good.dut.mem.ram[126]!==32'h35bbe90e)
                $fatal(1,"probe mismatch pass=%b fail=%b bad=%b/%b commands=%d expected_frame=%d sum=%h RAM=%h state=%h expect=%h pages=%d",
                    pass_led,fail_led,bad_pass,bad_fail,good.commands,good.expected_frame,good.expected_sum,good.dut.mem.ram[2048],good.state,{good.expect_cpu,good.expected_frame},good.pages);
            $display("Decimal address checks: %0d",decimal_checks);
            $display("Interrupts: IRQ=%0d NMI=%0d; stack low=%h; publications=%0d refusals=%0d",irqs,nmis,good.dut.mem.ram[126],published,rejected);
            $display("Pointer=%h, target0=%h, target1=%h, event counter=%h, RMW=%h",good.dut.mem.ram[2049],good.dut.mem.ram[2050],good.dut.mem.ram[2051],good.dut.mem.ram[2048],good.dut.mem.ram[2052]);
            repeat(100)@(negedge clock);
            if(!pass_led||fail_led||bad_pass||!bad_fail)$fatal(1,"verdict not sticky");
            $display("PASS probe run %0d: %0d clocks, %0d commands, frame %0d, sum %h, bad oracle refused",pass,cycles,good.commands,good.expected_frame,good.expected_sum);
        end
        $finish;
    end
endmodule
