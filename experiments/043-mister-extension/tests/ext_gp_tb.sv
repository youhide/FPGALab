`timescale 1ns/1ps
module ext_gp_tb;
    reg clk=0,reset=1,io_enable=0,fp_enable=0,io_strobe=0;
    reg[15:0] io_din=0;
    wire claim;wire[15:0] io_dout;
    wire[31:0] gp_out,gp_in;
    ext_gp_bridge bridge(clk,reset,io_enable,fp_enable,io_strobe,io_din,claim,io_dout,gp_out,gp_in);
    gp_echo echo(clk,reset,gp_out,gp_in);
    always #5 clk=~clk;
    integer requests=0,publications=0;
    reg old_toggle=0;
    always @(posedge clk)if(!reset)begin
        if(gp_out[31]!=old_toggle)publications=publications+1;
        old_toggle=gp_out[31];
    end
    task automatic start;
        begin @(negedge clk);io_enable=1;fp_enable=0;end
    endtask
    task automatic finish;
        begin @(negedge clk);io_enable=0;io_strobe=0;@(negedge clk);if(claim)$fatal(1,"extension claimed idle bus");end
    endtask
    task automatic word(input[15:0] data,input expect_claim,input[15:0] expected);
        begin
            @(negedge clk);io_din=data;io_strobe=1;@(negedge clk);io_strobe=0;
            if(claim!==expect_claim||(expect_claim&&io_dout!==expected))
                $fatal(1,"extension reply %h claim=%b expected=%h",data,claim,expected);
        end
    endtask
    task automatic publish(input[31:0] data,input[15:0] status);
        begin start();word(16'hf6a1,1,0);word(data[15:0],1,0);word(data[31:16],1,status);finish();end
    endtask
    task automatic response(input[31:0] expected);
        begin start();word(16'hf6a2,1,0);word(0,1,expected[15:0]);word(0,1,expected[31:16]);finish();end
    endtask
    reg [31:0] value,expected;
    integer i;
    initial begin
        repeat(5)@(negedge clk);reset=0;repeat(8)@(negedge clk);
        // Standard framework transaction contains magic as a data word, not prefix.
        start();word(16'h0001,0,0);word(16'hf6a1,0,0);word(16'hf6a2,0,0);finish();
        start();fp_enable=1;word(16'hf6a1,0,0);fp_enable=0;word(16'hf6a1,0,0);finish();
        start();word(16'hf6a0,1,16'h464c);word(0,1,1);finish();
        // Interrupted partial write must not reach the GP transport.
        start();word(16'hf6a1,1,0);word(16'h1234,1,0);finish();
        if(gp_out!=0)$fatal(1,"partial command escaped");
        for(i=0;i<256;i=i+1)begin
            value={1'(!gp_out[31]),31'(i*32'h9e3779b9)};
            publish(value,0);requests=requests+1;
            wait(gp_in[31]==value[31]);@(negedge clk);
            expected={value[31],value[30:0]^31'h35a1c6d2};
            response(expected);
            // Exact same encoded publication is a no-op.
            publish(value,0);response(expected);
            // Same toggle with changed data is rejected and cannot replace payload.
            publish(value^32'h00008000,16'he001);
            if(gp_out!==value)$fatal(1,"changed payload accepted");
        end
        if(publications!=requests)$fatal(1,"wrong GP publication count");
        $display("PASS: %0d GP publications; %0d exact retry publications ignored, partial/file/standard framing isolated",requests,requests);
        $finish;
    end
endmodule
