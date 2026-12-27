`timescale 1ns/1ps
module core_epoch_tb;
    reg clk=0,reset=1,io_enable=0,fp_enable=0,io_strobe=0;
    reg[15:0] io_din=0;wire claim;wire[15:0] io_dout;wire[31:0] gp_out,gp_in;
`ifdef NEAR_EXHAUSTION
    ext_gp_bridge #(.EPOCH_START(32'hfffffffe)) dut(clk,reset,io_enable,fp_enable,io_strobe,io_din,claim,io_dout,gp_out,gp_in);
`else
    ext_gp_bridge dut(clk,reset,io_enable,fp_enable,io_strobe,io_din,claim,io_dout,gp_out,gp_in);
`endif
    gp_echo echo(clk,reset,gp_out,gp_in);
    always #5 clk=~clk;
    task automatic start;begin @(negedge clk);io_enable=1;end endtask
    task automatic finish;begin @(negedge clk);io_enable=0;repeat(12)@(negedge clk);end endtask
    task automatic word(input[15:0] w,input[15:0] answer);
        begin @(negedge clk);io_din=w;io_strobe=1;@(negedge clk);io_strobe=0;
            if(claim!==1||io_dout!==answer)$fatal(1,"bad v3 reply %h expected %h got %h",w,answer,io_dout);end
    endtask
    task automatic query(input[31:0] e,input[15:0] final_reply);
        begin start();word(16'hf6a3,16'h4c45);word(0,e[15:0]);word(0,e[31:16]);word(16'h5aa5,final_reply);finish();end
    endtask
    task automatic arm(input[31:0] e,input[15:0] final_reply);
        begin start();word(16'hf6a4,16'h4c41);word(e[15:0],0);word(e[31:16],0);word(16'h5aa5,final_reply);finish();end
    endtask
    task automatic not_armed;
        begin start();word(16'hf6a1,16'he003);finish();start();word(16'hf6a2,16'he003);finish();
            if(gp_out!==0)$fatal(1,"unauthorized publication");end
    endtask
    task automatic live_write;
        begin start();word(16'hf6a1,16'h4c57);word(0,0);word(16'h8000,0);word(16'h5aa5,16'h434d);finish();
            if(gp_out!==32'h80000000)$fatal(1,"authorized publication missing");end
    endtask
    task automatic soft_reset;
        begin @(negedge clk);reset=1;repeat(10)@(negedge clk);reset=0;repeat(20)@(negedge clk);end
    endtask
    integer i;
    initial begin
        repeat(10)@(negedge clk);reset=0;repeat(20)@(negedge clk);
        start();word(16'hf6a0,16'h464c);word(0,3);finish();
`ifdef NEAR_EXHAUSTION
        query(32'hfffffffe,16'h434d);arm(32'hfffffffe,16'h434d);live_write();
        soft_reset();query(32'hffffffff,16'h434d);arm(32'hffffffff,16'h434d);live_write();
        soft_reset();query(32'hffffffff,16'he003);arm(32'hffffffff,16'he003);not_armed();
        soft_reset();query(32'hffffffff,16'he003);not_armed();
        $display("PASS: exhausted generation saturates; never reuses or authorizes");
`else
        query(1,16'h434d);not_armed();arm(1,16'h434d);live_write();
        for(i=2;i<=65;i=i+1)begin
            soft_reset();
            not_armed();query(i,16'h434d);arm(i-1,16'he003);not_armed();
            arm(i,16'h434d);arm(i,16'h434d);live_write();
        end
        $display("PASS: 64 soft resets; stale arm rejected, 128 unauthorized read/write pairs blocked, 65 fresh writes");
`endif
        $finish;
    end
endmodule
