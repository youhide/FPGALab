`timescale 1ns/1ps
module arbiter_tb;
    localparam ADDR_BITS=15;
    reg clk=0,reset=1;
    reg a_valid=0,a_write=1,a_rsp_ready=0,b_valid=0,b_rsp_ready=0;
    reg[ADDR_BITS-1:0] a_addr=0;
    reg[11:0] b_addr=0;
    reg[31:0] a_wdata=0;
    wire a_ready,a_rsp_valid,a_error,b_ready,b_rsp_valid,b_error;
    wire[31:0] a_rdata,b_rdata;
    wire req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    wire[ADDR_BITS-1:0] addr;
    wire[31:0] wdata,rdata;
    memory_arbiter arb(clk,reset,a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rsp_ready,a_rdata,
        b_valid,b_addr,b_ready,b_rsp_valid,b_error,b_rsp_ready,b_rdata,req_valid,req_write,addr,wdata,req_ready,
        rsp_valid,rsp_error,rsp_ready,rdata);
    memory_model mem(clk,reset,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready,1'b0,32'd0);
    always #5 clk=~clk;
    integer a_count=0,b_count=0,contended=0,requests=0,responses=0,k;
    reg stalled=0;
    reg[ADDR_BITS+32:0] payload;
    always @(posedge clk)if(!reset)begin
        if(a_valid&&b_valid)contended=contended+1;
        if(stalled&&(!req_valid||payload!=={req_write,addr,wdata}))$fatal(1,"lost stable request");
        stalled<=req_valid&&!req_ready;
        if(stalled||req_valid)payload<={req_write,addr,wdata};
        if(req_valid&&req_ready)requests=requests+1;
        if(rsp_valid&&rsp_ready)responses=responses+1;
        if(responses>requests||requests-responses>1||a_rsp_valid&&b_rsp_valid)$fatal(1,"response ownership broken");
    end
    task automatic writer;
        integer n;
        begin
            for(n=0;n<40;n=n+1)begin
                @(negedge clk);a_valid=1;a_addr=4096+n;a_wdata=32'h12345678^n;
                // Sample handshake on rising edges.
                do @(posedge clk);while(!a_ready);
                @(negedge clk);a_valid=0;
                do @(posedge clk);while(!a_rsp_valid);
                if(a_error)$fatal(1,"unexpected writer error");
                repeat(n%3)@(negedge clk);
                a_rsp_ready=1;@(posedge clk);@(negedge clk);a_rsp_ready=0;a_count=a_count+1;
            end
        end
    endtask
    task automatic reader;
        integer n;
        begin
            for(n=0;n<40;n=n+1)begin
                @(negedge clk);b_valid=1;b_addr=n;
                do @(posedge clk);while(!b_ready);
                @(negedge clk);b_valid=0;
                do @(posedge clk);while(!b_rsp_valid);
                if(b_error||b_rdata!==(32'habcdef00+n))$fatal(1,"wrong read response");
                repeat(3)@(negedge clk);
                if(b_rdata!==(32'habcdef00+n)||!b_rsp_valid)$fatal(1,"response changed while stalled");
                b_rsp_ready=1;@(posedge clk);@(negedge clk);b_rsp_ready=0;b_count=b_count+1;
            end
        end
    endtask
    initial begin
        @(posedge clk);#1;
        for(k=0;k<40;k=k+1)mem.ram[k]=32'habcdef00+k;
        @(negedge clk);reset=0;
        fork writer();reader();join
        if(requests!=80||responses!=80||a_count!=40||b_count!=40||contended==0)$fatal(1,"arbitration coverage");
        for(k=0;k<40;k=k+1)if(mem.ram[4096+k]!==(32'h12345678^k))$fatal(1,"lost write");
        $display("PASS: 80 contended-port transactions, %0d competing request cycles, exact responses and writes",contended);
        $finish;
    end
endmodule
