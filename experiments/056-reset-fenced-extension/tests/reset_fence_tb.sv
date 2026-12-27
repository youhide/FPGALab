`timescale 1ns/1ps
module reset_fence_tb;
    reg clk=0,reset=1,io_enable=0,fp_enable=0,io_strobe=0;
    reg[15:0] io_din=0;
    wire claim;wire[15:0] io_dout;wire[31:0] gp_out,gp_in;
`ifdef REAL_WRAPPER
    wire[45:0] hps_bus;
    assign hps_bus[31:16]=io_din;
    assign hps_bus[35:33]={fp_enable,io_enable,io_strobe};
    emu dut(.CLK_50M(clk),.RESET(reset),.HPS_BUS(hps_bus));
    assign claim=dut.extension_bus[32];
    assign io_dout=hps_bus[15:0];
    assign gp_out=dut.gp_out;
    assign gp_in=dut.gp_in;
`else
    ext_gp_bridge bridge(clk,reset,io_enable,fp_enable,io_strobe,io_din,claim,io_dout,gp_out,gp_in);
    gp_echo echo(clk,reset,gp_out,gp_in);
`endif
    always #10 clk=~clk;
    integer checks=0,accepted=0;
    task automatic start;
        begin @(negedge clk);io_enable=1;fp_enable=0;end
    endtask
    task automatic finish;
        begin @(negedge clk);io_enable=0;fp_enable=0;io_strobe=0;repeat(12)@(negedge clk);
            if(claim)$fatal(1,"claimed idle");end
    endtask
    task automatic word(input[15:0] w);
        begin @(negedge clk);io_din=w;io_strobe=1;@(negedge clk);io_strobe=0;end
    endtask
    task automatic stale(input[15:0] w);
        begin word(w);checks=checks+1;if(claim!==0||gp_out!==0)$fatal(1,"reset-held frame reinterpreted: %h",w);end
    endtask
    task automatic live(input[15:0] w,input[15:0] expected);
        begin word(w);if(claim!==1||io_dout!==expected)$fatal(1,"fresh frame rejected %h claim %b reply %h",w,claim,io_dout);end
    endtask
    integer i,j;
    initial begin
        repeat(10)@(negedge clk);
`ifdef REAL_WRAPPER
        // Initialize actual upstream status/buttons while core reset is asserted.
        start();word(16'h0001);word(0);finish();
        start();word(16'h001e);for(i=0;i<8;i=i+1)word(0);finish();
`endif
        reset=0;repeat(40)@(negedge clk);
        for(i=0;i<48;i=i+1)begin
            start();
            if(i%3>=1)live(16'hf6a1,0);
            if(i%3>=2)live(16'h0000,0);
            // Host stays selected across reset, including valid-looking
            // payload words from a now-invalid transaction.
            @(negedge clk);reset=1;repeat(10)@(negedge clk);reset=0;
            repeat(2+i%13)@(negedge clk);
            stale(16'hf6a1);stale(0);stale(16'h8000);
            stale(16'hf6a0);stale(0);stale(16'hf6a2);stale(0);stale(0);
            repeat(24)@(negedge clk);
            if(gp_out!==0)$fatal(1,"stale publication changed GP output");
            finish();
            // A fresh, post-idle transaction must work again.
            start();live(16'hf6a0,16'h464c);live(0,1);finish();
            start();live(16'hf6a1,0);live(0,0);live(16'h8000,0);finish();
            j=0;while(gp_in[31]!==1)begin @(negedge clk);j=j+1;if(j>200)$fatal(1,"fresh GP ack timed out");end
            if(gp_out!==32'h80000000)$fatal(1,"fresh GP publication incorrect");
            accepted=accepted+1;
            // Make next iteration start with clean transport before its partial command.
            @(negedge clk);reset=1;repeat(10)@(negedge clk);reset=0;repeat(40)@(negedge clk);
        end
        $display("PASS: %0d stale words ignored over 48 active-frame resets; %0d fresh commands acknowledged",checks,accepted);
        $finish;
    end
    initial begin #100000000;$fatal(1,"test timed out");end
endmodule
