`timescale 1ns/1ps
module pcm_tb;
    reg clk=0,reset=1,valid=0;
    reg signed[15:0] input_sample=0;
    wire ready;
    wire signed[15:0] pcm;
    pcm_pacer dut(clk,reset,valid,input_sample,ready,pcm);
    always #1 clk=~clk;
    integer i,cycles=0,last_tick=0,ticks=0,nonzero=0,silent_ticks=0,min_gap=99999,max_gap=0;
    reg signed[15:0] expected=0;
    reg tick;
    initial begin
        repeat(4)@(negedge clk);reset=0;
        for(i=1;i<=1000000;i=i+1)begin
            valid=(ticks%7)<4;
            input_sample=16'((ticks*883)^16'h7bac);
            @(posedge clk);
            tick=ready;
            if(tick)begin
                if(last_tick!=0)begin
                    if(i-last_tick<1041||i-last_tick>1042)$fatal(1,"sample spacing");
                    if(i-last_tick<min_gap)min_gap=i-last_tick;
                    if(i-last_tick>max_gap)max_gap=i-last_tick;
                end
                last_tick=i;ticks=ticks+1;
                if(valid)begin expected=input_sample;nonzero=nonzero+1;end
                else begin expected=0;silent_ticks=silent_ticks+1;end
            end
            #0.1;
            if(pcm!==expected)$fatal(1,"PCM output mismatch");
            @(negedge clk);
        end
        if(ticks!=960||min_gap!=1041||max_gap!=1042)$fatal(1,"fractional rate mismatch");
        reset=1;@(negedge clk);if(pcm!==0||ready)$fatal(1,"reset not silent");
        reset=0;repeat(1041)begin @(posedge clk);if(ready)$fatal(1,"early tick after reset");end
        @(negedge clk);if(!ready)$fatal(1,"missing first tick after reset");
        $display("PASS: 1,000,000 clocks, %0d exact sample enables, gaps %0d/%0d cycles, %0d accepted and %0d silence ticks; reset phase verified",ticks,min_gap,max_gap,nonzero,silent_ticks);
        $finish;
    end
endmodule
