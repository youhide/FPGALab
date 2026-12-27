`timescale 1ns/1ps
module adapter_guard_tb;
    reg clk=0,reset=1,valid=0,inject_error=0;
    reg[1:0] op=0;
    reg[11:0] address=0;
    reg[31:0] data=0,target=0,confirmed_next=0;
    wire ready,done,rejected,fault,pool_valid,pool_ready,pool_done,pool_rejected,pool_fault,pool_full,frame_open;
    wire[31:0] pool_floor,pool_data,pool_target,pool_frame;
    wire[2:0] pool_op,allocated;
    wire[11:0] pool_address;
    wire req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    wire[12:0] addr;
    wire[31:0] wdata,rdata;
    pool_adapter adapter(clk,reset,valid,op,address,data,target,confirmed_next,ready,done,rejected,fault,
        pool_floor,pool_valid,pool_op,pool_address,pool_data,pool_target,pool_ready,pool_done,pool_rejected,pool_fault,pool_full);
    pooled_undo #(.POOL_BITS(2)) pool(clk,reset,pool_valid,pool_op,pool_address,pool_data,pool_target,
        pool_ready,pool_done,pool_rejected,pool_full,pool_fault,frame_open,pool_frame,pool_floor,allocated,
        req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
    memory_model #(.WORDS(4224),.BANKS(1)) mem(clk,reset,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready,inject_error,32'd0);
    always #5 clk=~clk;
    integer accepted_writes=0;
    always @(posedge clk)if(!reset&&pool_valid&&pool_ready&&pool_op==1)accepted_writes=accepted_writes+1;
    task automatic cmd(input[1:0] operation,input[11:0] a,input[31:0] value,input bit fail);
        begin
            @(negedge clk);if(!ready)$fatal(1,"not ready");
            valid=1;op=operation;address=a;data=value;
            @(posedge clk);#1;
            while(!done)begin @(negedge clk);valid=0;@(posedge clk);#1;end
            if(rejected!==fail||fault!==fail)$fatal(1,"unexpected adapter result");
            @(negedge clk);valid=0;
        end
    endtask
    integer i;
    initial begin
        @(posedge clk);#1;for(i=0;i<4096;i=i+1)mem.ram[i]=32'(i);
        repeat(3)@(negedge clk);reset=0;
        cmd(0,0,0,0);cmd(1,0,32'h1000,0);
        cmd(1,32,32'h2000,1); // second distinct write violates immutable CPU contract
        if(ready||pool_fault||allocated!=1||accepted_writes!=1||mem.ram[32]!=32||pool_frame!=0)
            $fatal(1,"bound violation escaped into RAM or frame publication");
        @(negedge clk);reset=1;repeat(2)@(negedge clk);reset=0;
        confirmed_next=1;cmd(0,0,0,1); // cannot release beyond published frame 0
        if(pool_frame!=0||pool_floor!=0||frame_open||allocated!=0||ready)$fatal(1,"invalid confirmed frontier escaped");
        $display("PASS: extra-write contract violation and impossible confirmed floor quarantined before forwarding");
        $finish;
    end
    initial begin #10000000;$fatal(1,"timeout");end
endmodule
