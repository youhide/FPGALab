`timescale 1ns/1ps
module pool_wrap_tb;
    reg clk=0,reset=1,valid=0,req_ready=1,rsp_valid=0,rsp_error=0;
    reg[2:0] op=0;
    reg[3:0] write_address=0;
    reg[31:0] write_data=0,target_frame=0,rdata=0;
    wire ready,done,rejected,pool_full,fault,frame_open,req_valid,req_write,rsp_ready;
    wire[31:0] published_frame,retained_floor,wdata;
    wire[2:0] allocated_pages;
    wire[4:0] addr;
    reg[31:0] ram[0:31];
    pooled_undo #(.MEMORY_BITS(4),.PAGE_BITS(2),.POOL_BITS(2),.RESET_FRAME(32'hfffffffe)) dut(
        clk,reset,valid,op,write_address,write_data,target_frame,ready,done,rejected,pool_full,fault,frame_open,
        published_frame,retained_floor,allocated_pages,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
    always #5 clk=~clk;
    always @(posedge clk)begin
        if(reset)begin rsp_valid<=0;rdata<=0;end
        else if(req_valid&&!rsp_valid)begin
            if(req_write)ram[addr]<=wdata;else rdata<=ram[addr];
            rsp_valid<=1;
        end else if(rsp_valid&&rsp_ready)rsp_valid<=0;
    end
    task automatic cmd(input[2:0] operation,input[3:0] address,input[31:0] data,target);
        begin
            @(negedge clk);valid=1;op=operation;write_address=address;write_data=data;target_frame=target;
            @(posedge clk);#1;
            while(!done)begin @(negedge clk);valid=0;@(posedge clk);#1;end
            if(rejected||fault)$fatal(1,"wrap unexpectedly rejected");
            @(negedge clk);valid=0;
        end
    endtask
    integer i;
    initial begin
        for(i=0;i<16;i=i+1)ram[i]=32'(i);
        repeat(3)@(negedge clk);reset=0;
        cmd(0,0,0,0);cmd(1,0,10,0);cmd(2,0,0,0);
        cmd(0,0,0,0);cmd(1,0,20,0);cmd(2,0,0,0);
        cmd(0,0,0,0);cmd(1,0,30,0);cmd(2,0,0,0);
        if(published_frame!=1||allocated_pages!=3)$fatal(1,"wrap frame");
        cmd(5,0,0,32'hffffffff);
        if(retained_floor!=32'hffffffff||allocated_pages!=2)$fatal(1,"wrap release");
        cmd(3,0,0,32'hffffffff);
        if(published_frame!=32'hffffffff||ram[0]!=10||allocated_pages!=0)$fatal(1,"wrap rewind");
        for(i=1;i<16;i=i+1)if(ram[i]!==32'(i))$fatal(1,"wrap RAM");
        $display("PASS: pool frame wrap across ffffffff, selective release and rewind");
        $finish;
    end
    initial begin #1000000;$fatal(1,"timeout");end
endmodule
