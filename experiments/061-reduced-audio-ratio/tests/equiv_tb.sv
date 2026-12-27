`timescale 1ns/1ps
module compare_rate #(parameter CLOCK_HZ=50000000,SAMPLE_HZ=48000)(
    input clk,reset,valid,input signed[15:0] sample,output reg[31:0] checked=0);
    wire a_ready,b_ready;wire signed[15:0] a_pcm,b_pcm;
    legacy_pacer #(.CLOCK_HZ(CLOCK_HZ),.SAMPLE_HZ(SAMPLE_HZ)) a(clk,reset,valid,sample,a_ready,a_pcm);
    pcm_pacer #(.CLOCK_HZ(CLOCK_HZ),.SAMPLE_HZ(SAMPLE_HZ)) b(clk,reset,valid,sample,b_ready,b_pcm);
    always @(posedge clk)begin
        if(a_ready!==b_ready)$fatal(1,"ready mismatch: %0d/%0d",CLOCK_HZ,SAMPLE_HZ);
        #0.1;
        if(a_pcm!==b_pcm)$fatal(1,"PCM mismatch: %0d/%0d",CLOCK_HZ,SAMPLE_HZ);
        checked=checked+1;
    end
endmodule
module equiv_tb;
    reg clk=0,reset=1,valid=0;reg signed[15:0] sample=0;reg[31:0] rng=32'h1f4d3a87;
    wire[31:0] checked[0:4];
    always #1 clk=~clk;
    compare_rate #(50000000,48000) rate0(clk,reset,valid,sample,checked[0]);
    compare_rate #(25000000,44100) rate1(clk,reset,valid,sample,checked[1]);
    compare_rate #(12000000,12000) rate2(clk,reset,valid,sample,checked[2]);
    compare_rate #(13,5) rate3(clk,reset,valid,sample,checked[3]);
    compare_rate #(1000,1000) rate4(clk,reset,valid,sample,checked[4]);
    integer n;
    initial begin
        repeat(3)@(negedge clk);
        for(n=0;n<1000000;n=n+1)begin
            rng=rng^(rng<<13);rng=rng^(rng>>17);rng=rng^(rng<<5);
            reset=(n%18111==0);valid=rng[3];sample=rng[31:16];
            @(negedge clk);
        end
        $display("PASS: %0d cycle-level equivalence checks across five ratios and repeated reset",checked[0]+checked[1]+checked[2]+checked[3]+checked[4]);
        $display("Default phase bits: legacy %0d reduced %0d", $bits(rate0.a.phase),$bits(rate0.b.phase));
        $finish;
    end
endmodule
