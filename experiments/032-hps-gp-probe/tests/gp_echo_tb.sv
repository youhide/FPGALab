`timescale 1ns/1ps
module gp_echo_tb;
    reg clk=0,reset=1;
    reg [31:0] host=0;
    wire [31:0] reply;
    gp_echo dut(clk,reset,host,reply);
    always #10 clk=~clk;
    reg [30:0] random_value=31'h1234567;
    reg phase;
    integer run,i,checks=0,commits=0,waits;
    always @(posedge clk) if(!reset&&dut.primed&&dut.settle) commits=commits+1;
    initial begin
        for(run=0;run<3;run=run+1)begin
            reset=1;
            // Both reset phases exercised. A high request at reset is a baseline,
            // not a new operation. Keep data stable until re-primed.
            host={run[0],31'h7abc};
            repeat(5)@(negedge clk);reset=0;
            repeat(8)@(negedge clk);
            if(reply[31]!==host[31]||reply[30:0]!==0)$fatal(1,"reset alignment");
            for(i=0;i<128;i=i+1)begin
                random_value={random_value[29:0],random_value[30]^random_value[27]};
                // Payload settles before toggle; the clocks are deliberately not aligned.
                #(3+(i%9));host[30:0]=random_value;
                #(21+(i%11));phase=!host[31];host[31]=phase;
                waits=0;
                while(reply[31]!==phase)begin
                    @(negedge clk);waits=waits+1;
                    if(waits>8)$fatal(1,"ack timeout");
                end
                if(reply[30:0]!== (random_value^31'h35a1c6d2))$fatal(1,"payload mismatch");
                checks=checks+1;
                repeat(1+i%5)begin
                    @(negedge clk);
                    if(reply!=={phase,random_value^31'h35a1c6d2})$fatal(1,"duplicate completion or unstable result");
                end
            end
        end
        if(commits!=checks)$fatal(1,"commit count mismatch %0d",commits);
        $display("PASS: %0d transactions; three reset-aligned sessions, exact payload and stable acknowledgements",checks);
        $finish;
    end
endmodule
