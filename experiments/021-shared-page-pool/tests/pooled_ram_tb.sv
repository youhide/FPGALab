`timescale 1ns/1ps
module pooled_ram_tb;
    reg clk=0,reset=1,valid=0;
    reg[2:0] op=0;
    reg[11:0] write_address=0;
    reg[31:0] write_data=0,target_frame=0;
    wire boot_ready,ready,done,rejected,pool_full,fault,frame_open;
    wire[31:0] published_frame,retained_floor;
    wire[5:0] allocated_pages;
    reg load_valid=0,load_rsp_ready=0;
    reg[11:0] load_address=0;
    wire load_ready,load_rsp_valid,load_error;
    wire[31:0] load_data;
    pooled_ram_top dut(clk,reset,valid,op,write_address,write_data,target_frame,boot_ready,ready,done,rejected,pool_full,fault,frame_open,
        published_frame,retained_floor,allocated_pages,load_valid,load_address,load_ready,load_rsp_valid,load_error,load_rsp_ready,load_data);
    always #5 clk=~clk;
    task automatic cmd(input[2:0] operation,input[11:0] addr,input[31:0] value,target);
        begin
            @(negedge clk);if(!ready)$fatal(1,"not ready");valid=1;op=operation;write_address=addr;write_data=value;target_frame=target;
            @(posedge clk);#1;
            while(!done)begin @(negedge clk);valid=0;@(posedge clk);#1;end
            if(rejected||fault||pool_full)$fatal(1,"unexpected reject");
            @(negedge clk);valid=0;
        end
    endtask
    task automatic read_word(input[11:0] address,input[31:0] expected);
        begin
            @(negedge clk);load_valid=1;load_address=address;
            @(posedge clk);while(!load_ready)@(posedge clk);
            @(negedge clk);load_valid=0;load_rsp_ready=1;
            @(posedge clk);while(!load_rsp_valid)@(posedge clk);
            if(load_error||load_data!==expected)$fatal(1,"load mismatch %d",address);
            @(negedge clk);load_rsp_ready=0;
        end
    endtask
    integer i;
    initial begin
        repeat(3)@(negedge clk);reset=0;
        wait(boot_ready);@(negedge clk);
        cmd(0,0,0,0);cmd(1,0,32'hface,0);cmd(1,4095,32'hbeef,0);cmd(2,0,0,0);
        cmd(0,0,0,0);cmd(1,0,32'hcafe,0);cmd(4,0,0,0);
        read_word(0,32'hface);read_word(4095,32'hbeef);if(allocated_pages!=2||published_frame!=1)$fatal(1,"abort");
        cmd(3,0,0,0);
        if(allocated_pages!=0||published_frame!=0)$fatal(1,"rewind");
        for(i=0;i<4096;i=i+1)read_word(12'(i),32'(i)*32'h9e3779b9);
        $display("PASS: synthesizable pool/RAM top boot, write, abort and 4096 restored words");
        $finish;
    end
    initial begin #10000000;$fatal(1,"timeout");end
endmodule
