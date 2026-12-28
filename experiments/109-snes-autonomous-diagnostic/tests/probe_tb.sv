module probe_tb;
    logic clk=0,reset=1;always #5 clk=!clk;
    wire complete,passed,bad_complete,bad_passed;
    wire [7:0] stage,bad_stage;
    wire [31:0] checked_words,master_ticks,published_frame,bad_words;
    wire [127:0] observed_cpu;
    wire [52:0] observed_time;
    snes_timed_diagnostic probe(clk,reset,complete,passed,stage,checked_words,master_ticks,published_frame,observed_cpu,observed_time);
    snes_timed_diagnostic #(.BAD_ORACLE(1)) bad(clk,reset,bad_complete,bad_passed,bad_stage,bad_words,,,,);
    integer cycles=0,run_index;
    task tick;begin @(posedge clk);#1;end endtask
    initial begin
        for(run_index=0;run_index<2;run_index=run_index+1)begin
            repeat(3)tick();@(negedge clk);reset=0;cycles=0;
            while(!complete||!bad_complete)begin tick();cycles=cycles+1;if(cycles>3000000)$fatal(1,"timeout stage=%h bad=%h",stage,bad_stage);end
            if(!passed||bad_passed||checked_words!=197120||bad_words!=4||published_frame!=2)$fatal(1,"probe verdict passed=%b stage=%h words=%d bad=%b/%h/%d",passed,stage,checked_words,bad_passed,bad_stage,bad_words);
            $display("autonomous run=%0d cycles=%0d checked_words=%0d master_ticks=%0d CPU=%h time=%h bad_oracle_words=%0d",run_index,cycles,checked_words,master_ticks,observed_cpu,observed_time,bad_words);
            @(negedge clk);reset=1;
        end
        $finish;
    end
endmodule
