`timescale 1ns/1ps
module trailer_tb;
    reg clk=0,reset=1,io_enable=0,fp_enable=0,io_strobe=0;
    reg[15:0] io_din=0;
    wire claim;wire[15:0] io_dout;wire[31:0] gp_out,gp_in;
`ifdef REAL_WRAPPER
    wire[45:0] hps_bus;assign hps_bus[31:16]=io_din;assign hps_bus[35:33]={fp_enable,io_enable,io_strobe};
    emu dut(.CLK_50M(clk),.RESET(reset),.HPS_BUS(hps_bus));
    assign claim=dut.extension_bus[32];assign io_dout=hps_bus[15:0];
    assign gp_out=dut.gp_out;assign gp_in=dut.gp_in;
`else
    ext_gp_bridge bridge(clk,reset,io_enable,fp_enable,io_strobe,io_din,claim,io_dout,gp_out,gp_in);
    gp_echo echo(clk,reset,gp_out,gp_in);
`endif
    always #10 clk=~clk;
    task automatic start;
        begin @(negedge clk);io_enable=1;fp_enable=0;end
    endtask
    task automatic finish;
        begin @(negedge clk);io_enable=0;fp_enable=0;io_strobe=0;repeat(12)@(negedge clk);end
    endtask
    task automatic word(input[15:0] w);
        begin @(negedge clk);io_din=w;io_strobe=1;@(negedge clk);io_strobe=0;end
    endtask
    task automatic live(input[15:0] w,input[15:0] expected);
        begin word(w);if(claim!==1||io_dout!==expected)$fatal(1,"v2 reply %h expected %h got %h",w,expected,io_dout);end
    endtask
    task automatic partial;
        begin start();live(16'hf6a1,16'h4c57);live(0,0);live(16'h8000,0);
            if(gp_out!==0)$fatal(1,"commit before trailer");end
    endtask
    task automatic good;
        integer j;
        begin partial();live(16'h5aa5,16'h434d);finish();
            j=0;while(gp_in[31]!==1)begin @(negedge clk);j=j+1;if(j>200)$fatal(1,"ACK");end
            if(gp_out!==32'h80000000)$fatal(1,"bad commit");end
    endtask
    task automatic cycle_reset;
        begin @(negedge clk);reset=1;repeat(10)@(negedge clk);reset=0;repeat(40)@(negedge clk);end
    endtask
    integer i,j,ignored=0,committed=0;
    reg[31:0] snapshot;
    initial begin
        repeat(10)@(negedge clk);
`ifdef REAL_WRAPPER
        start();word(16'h0001);word(0);finish();
        start();word(16'h001e);for(i=0;i<8;i=i+1)word(0);finish();
`endif
        reset=0;repeat(40)@(negedge clk);
        for(i=0;i<48;i=i+1)begin
            // An entire old three-word write still does not commit.
            partial();finish();if(gp_out!==0)$fatal(1,"truncated commit");
            partial();live(0,16'he002);finish();if(gp_out!==0)$fatal(1,"invalid trailer commit");
            start();
            if(i%4>=1)live(16'hf6a1,16'h4c57);
            if(i%4>=2)live(0,0);
            if(i%4>=3)live(16'h8000,0);
            cycle_reset();
            // No prefix/trailer can be recognized until a fresh select.
            word(16'hf6a1);if(claim!==0)$fatal(1,"stale claim");
            word(0);word(16'h8000);word(16'h5aa5);
            if(claim!==0||gp_out!==0)$fatal(1,"stale trailer commit");
            ignored=ignored+4;finish();
            start();live(16'hf6a0,16'h464c);live(0,2);finish();
            good();committed=committed+1;
            // Exact retry remains harmless, then atomic read uses its own marker.
            start();live(16'hf6a1,16'h4c57);live(0,0);live(16'h8000,0);live(16'h5aa5,16'h434d);finish();
            if(gp_out!==32'h80000000)$fatal(1,"retry changed request");
            snapshot=gp_in;
            start();live(16'hf6a2,16'h4c52);live(0,snapshot[15:0]);live(0,snapshot[31:16]);live(16'h5aa5,16'h434d);finish();
            // Reset partway through read: trailer cannot certify the old frame.
            start();live(16'hf6a2,16'h4c52);live(0,snapshot[15:0]);cycle_reset();
            word(0);word(16'h5aa5);if(claim!==0||gp_out!==0)$fatal(1,"stale read certified");
            ignored=ignored+2;finish();repeat(40)@(negedge clk);
        end
        $display("PASS: %0d stale words ignored, %0d fresh writes, 48 truncated and 48 malformed writes refused, 48 exact retries, 48 atomic reads; 96 active-frame resets",ignored,committed);
        $finish;
    end
    initial begin #100000000;$fatal(1,"timeout");end
endmodule
