`timescale 1ns/1ps
// Deliberately unrelated core: 64-bit accumulator and frame counter.
// Start near wrap, retain only four frames, and correct across wraparound.
module generic_tb;
    localparam [63:0] INITIAL={32'd0,32'hffff_fffe};
    reg clk=0, reset=1, valid=0, correction_player=0;
    reg [1:0] op=0,p1=0,p2=0,correction_input=0;
    reg [31:0] correction_frame=0;
    wire ready,done,rejected,step,restore;
    wire [1:0] core_p1,core_p2;
    wire [63:0] published,checkpoint;
    reg [63:0] state;
    rollback_engine #(.STATE_BITS(64),.WINDOW_BITS(2),.RESET_CHECKPOINT(INITIAL)) dut (
        .clk(clk),.reset(reset),.valid(valid),.op(op),.p1(p1),.p2(p2),
        .correction_frame(correction_frame),.correction_player(correction_player),
        .correction_input(correction_input),.ready(ready),.done(done),.rejected(rejected),
        .published_state(published),.core_state(state),.core_step(step),
        .core_restore(restore),.core_p1(core_p1),.core_p2(core_p2),.core_checkpoint(checkpoint)
    );
    always #5 clk=~clk;
    always @(posedge clk) begin
        if (reset) state<=INITIAL;
        else if (restore) state<=checkpoint;
        else if (step) begin
            state[31:0]<=state[31:0]+32'd1;
            state[63:32]<=state[63:32]+{30'd0,core_p1}+{28'd0,core_p2,2'b00};
        end
    end
    task automatic command(input [1:0] operation,a,b, input [31:0] frame,
        input player,input [1:0] input_mask,input reject,
        input [31:0] expected_frame,expected_sum,input integer expected_cycles);
        reg [63:0] prior;
        integer cycles;
        begin
            @(negedge clk); reset=0; #1;
            if (!ready) $fatal(1,"not ready");
            prior=published;
            valid=1; op=operation;p1=a;p2=b;
            correction_frame=frame;correction_player=player;correction_input=input_mask;
            @(posedge clk); #1; cycles=1;
            while(!done) begin
                if (published!==prior || ready) $fatal(1,"intermediate state");
                @(negedge clk);valid=0;
                @(posedge clk);#1;cycles=cycles+1;
                if(cycles>11) $fatal(1,"window bound exceeded");
            end
            if (published!=={expected_sum,expected_frame} || rejected!==reject ||
                cycles!=expected_cycles || !ready) $fatal(1,"generic command failed");
        end
    endtask
    initial begin
        @(posedge clk); #1;
        if (published!==INITIAL) $fatal(1,"generic reset failed");
        command(1,1,2,0,0,0,0,32'hffff_ffff,9,3);
        command(1,2,1,0,0,0,0,0,15,3);
        command(1,3,0,0,0,0,0,1,18,3);
        command(1,0,3,0,0,0,0,2,30,3);
        command(2,0,0,32'hffff_fffe,0,0,0,2,29,11);
        command(2,0,0,32'hffff_ffff,1,0,0,2,25,9);
        command(1,1,1,0,0,0,0,3,30,3);
        command(2,0,0,32'hffff_fffe,0,3,1,3,30,1);
        command(2,0,0,0,0,2,0,3,29,9);
        @(negedge clk); valid=0;
        $display("PASS: 9 generic-core commands, 64-bit state, 4-frame history, frame wraparound");
        $finish;
    end
endmodule
