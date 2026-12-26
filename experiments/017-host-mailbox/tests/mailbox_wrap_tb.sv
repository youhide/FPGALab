`timescale 1ns/1ps
module mailbox_wrap_tb;
    reg clk=0,reset=1,fault=0,bus_valid=0,bus_write=0,bus_rsp_ready=0;
    reg[5:0] bus_addr=0;
    reg[31:0] bus_wdata=0;
    wire bus_ready,bus_rsp_valid,bus_rsp_error,host_valid,confirm_valid,render_start;
    wire[31:0] bus_rdata,correction_frame,confirm_frame;
    wire[1:0] host_op,p1,p2,correction_input;
    wire correction_player;
    reg host_done=0;
    reg[255:0] published_regs=0;
    integer executed=0,checks=0;
    host_mailbox #(.RESET_SEQUENCE(32'hfffffffe)) dut(.clk(clk),.reset(reset),.boot_ready(1'b1),.fault(fault),
        .bus_valid(bus_valid),.bus_write(bus_write),.bus_addr(bus_addr),.bus_wdata(bus_wdata),
        .bus_ready(bus_ready),.bus_rsp_valid(bus_rsp_valid),.bus_rsp_error(bus_rsp_error),.bus_rdata(bus_rdata),.bus_rsp_ready(bus_rsp_ready),
        .host_valid(host_valid),.host_op(host_op),.p1(p1),.p2(p2),.correction_frame(correction_frame),.correction_player(correction_player),.correction_input(correction_input),
        .host_ready(1'b1),.host_done(host_done),.host_rejected(1'b0),.confirm_valid(confirm_valid),.confirm_frame(confirm_frame),
        .confirm_ready(1'b1),.confirm_done(1'b0),.confirm_rejected(1'b0),.render_start(render_start),
        .render_allowed(1'b1),.render_ready(1'b1),.published_regs(published_regs),.confirmed_next(32'd0));
    always #5 clk=~clk;
    always @(posedge clk)begin
        if(reset)begin host_done<=0;published_regs<=0;executed<=0;end
        else begin
            host_done<=host_valid;
            if(host_valid)begin
                if(host_op!=1)$fatal(1,"unexpected operation");
                published_regs<=published_regs+1;executed<=executed+1;
            end
        end
    end
    task automatic bus(input bit write,input[5:0] address,input[31:0] value,input bit error_expected,output reg[31:0] result);
        begin
            @(negedge clk);bus_valid=1;bus_write=write;bus_addr=address;bus_wdata=value;
            @(posedge clk);#1;
            if(!bus_rsp_valid||bus_rsp_error!==error_expected)$fatal(1,"bus error");
            result=bus_rdata;
            @(negedge clk);bus_valid=0;bus_rsp_ready=1;
            @(posedge clk);#1;
            @(negedge clk);bus_rsp_ready=0;checks=checks+1;
        end
    endtask
    reg[31:0] result;
    task automatic command(input[31:0] seq_id,expected_next,input[7:0] code);
        begin
            bus(1,6,seq_id,0,result);bus(0,0,0,0,result);
            while(result[0])bus(0,0,0,0,result);
            if(result[15:8]!=code||!result[2])$fatal(1,"completion code");
            bus(0,1,0,0,result);if(result!==expected_next)$fatal(1,"sequence wrap");
            bus(0,2,0,0,result);if(result!==seq_id)$fatal(1,"completion sequence");
            bus(1,6,seq_id,0,result); // retry completed request
        end
    endtask
    initial begin
        repeat(3)@(negedge clk);reset=0;
        bus(1,3,1,0,result);
        command(32'hfffffffe,32'hffffffff,0);
        command(32'hffffffff,0,0);
        command(0,1,0);
        bus(1,6,32'hffffffff,1,result); // stale older completion
        if(executed!=3)$fatal(1,"duplicate or stale command executed");
        @(negedge clk);fault=1;
        command(1,2,2); // quarantined core returns fault without request
        if(executed!=3)$fatal(1,"fault command executed");
        bus(0,8,0,0,result);if(result!=3)$fatal(1,"fault changed snapshot");
        $display("PASS: %0d mailbox wrap/fault transactions, three unique executions",checks);
        $finish;
    end
    initial begin #1000000;$fatal(1,"timeout");end
endmodule
