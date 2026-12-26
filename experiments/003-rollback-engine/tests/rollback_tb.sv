`timescale 1ns/1ps
module rollback_tb;
    reg clk=0, reset=0, valid=0, correction_player=0;
    reg [1:0] op=0,p1=0,p2=0,correction_input=0;
    reg [31:0] correction_frame=0;
    wire ready,done,rejected;
    wire [127:0] published_state;
    rally_rollback dut(clk,reset,valid,op,p1,p2,correction_frame,
        correction_player,correction_input,ready,done,rejected,published_state);
    always #5 clk=~clk;
    integer file, rc, operation, a, b, player, input_mask, expected_rejected;
    reg [31:0] target;
    reg [127:0] expected, previous;
    reg [4095:0] vector_path;
    integer count=0, steps=0, corrections=0, refusals=0, resets=0;
    integer cycles,max_cycles=0,depth,max_depth=0,total_replay=0;
    initial begin
        if (!$value$plusargs("vectors=%s", vector_path)) $fatal(1,"missing vectors");
        file=$fopen(vector_path,"r");
        if (file==0) $fatal(1,"cannot open vectors");
        while (!$feof(file)) begin
            @(negedge clk);
            rc=$fscanf(file,"%d %d %d %d %d %d %d %h\n",operation,a,b,target,
                player,input_mask,expected_rejected,expected);
            if (rc!=8) $fatal(1,"malformed vector %d",count);
            previous=published_state;
            if (operation==0) begin
                reset=1; valid=0;
                @(posedge clk); #1;
                if (published_state!==expected || done!==0) $fatal(1,"reset failed");
                resets=resets+1;
            end else begin
                reset=0; #1;
                if (!ready) $fatal(1,"not ready at command %d",count);
                valid=1; op=operation[1:0]; p1=a[1:0]; p2=b[1:0];
                correction_frame=target; correction_player=player[0]; correction_input=input_mask[1:0];
                @(posedge clk); #1;
                cycles=1;
                while (!done) begin
                    if (published_state!==previous || ready!==0)
                        $fatal(1,"intermediate state escaped at command %d",count);
                    // Deliberately drive an unrelated request during busy cycles.
                    // The consumer must not take it until ready is asserted.
                    @(negedge clk);
                    valid=1; op=1; p1=3; p2=3;
                    @(posedge clk); #1;
                    cycles=cycles+1;
                    if (cycles>67) $fatal(1,"latency exceeds structural bound");
                end
                if (published_state!==expected || rejected!==expected_rejected[0] || !ready)
                    $fatal(1,"command %d: got %h/%b expected %h/%d",count,published_state,rejected,expected,expected_rejected);
                if (expected_rejected!=0) begin
                    if (cycles!=1) $fatal(1,"rejection latency");
                    refusals=refusals+1;
                end else if (operation==2) begin
                    depth=previous[31:0]-target;
                    if (cycles!=2*depth+3) $fatal(1,"wrong replay duration");
                    corrections=corrections+1; total_replay=total_replay+depth;
                    if (depth>max_depth) max_depth=depth;
                end else begin
                    if (cycles!=3) $fatal(1,"advance latency");
                    steps=steps+1;
                end
                if (cycles>max_cycles) max_cycles=cycles;
            end
            count=count+1;
        end
        @(negedge clk); valid=0; reset=0;
        // Start a correction, interrupt it with synchronous reset, and prove
        // that the published state, history validity and interface recover.
        valid=1; op=2; correction_frame=published_state[31:0]-1;
        correction_input=2; correction_player=0;
        @(posedge clk); #1;
        if (ready || done) $fatal(1,"expected correction in flight");
        @(negedge clk); reset=1; valid=0;
        @(posedge clk); #1;
        if (published_state[31:0]!=0 || done || rejected) $fatal(1,"reset during replay failed");
        @(negedge clk); reset=0; valid=1; op=2; correction_frame=0;
        @(posedge clk); #1;
        if (!ready || !done || !rejected) $fatal(1,"stale history accepted after reset");
        $fclose(file);
        $display("PASS: %0d commands, %0d advances, %0d corrections, %0d rejects, %0d resets",count,steps,corrections,refusals,resets);
        $display("REPLAY: %0d frames, max depth %0d, max command latency %0d cycles; reset interruption passed",total_replay,max_depth,max_cycles);
        $finish;
    end
endmodule
