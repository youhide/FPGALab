`timescale 1ns/1ps
module predictive_bridge;
    reg clk=0,reset=1,valid=0,correction_player=0;
    reg [1:0] op=0,p1=0,p2=0,correction_input=0;
    reg [31:0] correction_frame=0;
    wire ready,done,rejected;
    wire [127:0] published_state;
    rally_rollback dut(clk,reset,valid,op,p1,p2,correction_frame,
        correction_player,correction_input,ready,done,rejected,published_state);
    integer rc,operation,a,b,player,buttons,cycles;
    reg [31:0] frame;
    reg [127:0] previous;
    always #5 clk=~clk;
    initial begin
        @(posedge clk); #1;
        $display("0 %032x 0",published_state); $fflush();
        forever begin
            @(negedge clk); reset=0; #1;
            rc=$fscanf(32'h80000000,"%d %d %d %d %d %d",operation,a,b,frame,player,buttons);
            if (rc==-1) $finish;
            if (rc!=6) $fatal(1,"malformed command");
            if (operation==9) $finish;
            if (!ready) $fatal(1,"command accepted while busy");
            previous=published_state;
            valid=1;op=operation[1:0];p1=a[1:0];p2=b[1:0];
            correction_frame=frame;correction_player=player[0];correction_input=buttons[1:0];
            @(posedge clk);#1;cycles=1;
            while(!done) begin
                if(published_state!==previous || ready) $fatal(1,"intermediate state visible");
                @(negedge clk);valid=0;
                @(posedge clk);#1;cycles=cycles+1;
                if(cycles>67) $fatal(1,"command timed out");
            end
            $display("%d %032x %d",rejected,published_state,cycles); $fflush();
        end
    end
endmodule
