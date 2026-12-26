`timescale 1ns/1ps
module ram_tb;
    reg clk=0,reset=1,req_valid=0,req_write=0,rsp_ready=0;
    reg[14:0] addr=0;
    reg[31:0] wdata=0;
    wire boot_ready,req_ready,rsp_valid,rsp_error;
    wire[31:0] rdata;
    console_ram dut(clk,reset,boot_ready,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
    always #5 clk=~clk;
    integer checks=0;
    task automatic command(input bit write,input[14:0] address,input[31:0] data,expected,input bit error_expected);
        begin
            @(negedge clk);
            if(!req_ready)$fatal(1,"not ready");
            req_valid=1;req_write=write;addr=address;wdata=data;
            @(posedge clk);#1;
            if(!rsp_valid||rsp_error!==error_expected||(!write&&!error_expected&&rdata!==expected))$fatal(1,"bad memory result %d",address);
            @(negedge clk);req_valid=0;
            repeat(3)begin
                @(posedge clk);#1;
                if(req_ready||!rsp_valid||rsp_error!==error_expected||(!write&&!error_expected&&rdata!==expected))$fatal(1,"response changed under stall");
            end
            @(negedge clk);rsp_ready=1;
            @(posedge clk);#1;if(rsp_valid)$fatal(1,"response not retired");
            @(negedge clk);rsp_ready=0;
            checks=checks+1;
        end
    endtask
    integer i,boot_cycles=0;
    initial begin
        repeat(3)@(negedge clk);reset=0;
        while(!boot_ready)begin
            @(posedge clk);#1;boot_cycles=boot_cycles+1;
            if(!boot_ready&&req_ready)$fatal(1,"accepted during boot");
        end
        if(boot_cycles!=4096)$fatal(1,"incorrect boot duration %d",boot_cycles);
        for(i=0;i<4096;i=i+1)command(0,15'(i),0,32'(i)*32'h9e3779b9,0);
        command(1,15'd20479,32'h1234abcd,0,0);
        command(0,15'd20479,0,32'h1234abcd,0);
        command(1,15'd20480,32'hdeadbeef,0,1);
        command(0,15'd20480,0,0,1);
        command(1,15'd0,32'hfedcba98,0,0);command(0,15'd0,0,32'hfedcba98,0);
        @(negedge clk);reset=1;
        @(posedge clk);#1;if(boot_ready||req_ready||rsp_valid)$fatal(1,"reset failed");
        @(negedge clk);reset=0;wait(boot_ready);
        command(0,15'd0,0,0,0);command(0,15'd4095,0,32'd4095*32'h9e3779b9,0);
        $display("PASS: %0d word RAM transactions, 4096-cycle boot, response stalls, bounds and reset",checks);
        $finish;
    end
    initial begin #10000000;$fatal(1,"timeout");end
endmodule
