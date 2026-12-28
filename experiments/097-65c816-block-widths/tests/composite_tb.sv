module composite_tb;
    logic clk=0,reset=1,req_valid=0,core_restore=0;
    logic [3:0] core_inputs=0;
    logic [159:0] restore_regs=0;
    wire req_ready,rsp_valid,rsp_error,core_write_valid,load_valid,load_rsp_ready;
    logic rsp_ready=0,core_write_ready=0,core_write_done=0,core_write_error=0;
    wire [11:0] core_write_address,load_address;
    wire [31:0] core_write_data;
    logic load_ready=0,load_rsp_valid=0,load_error=0;
    logic [31:0] load_data=0;
    wire [159:0] rsp_regs;
    frame816 dut(.*);
    always #5 clk=~clk;
    task automatic transact(input logic[159:0] value,input logic fail);
        integer elapsed;
        begin
            elapsed=0;
            while(!req_ready)begin @(negedge clk);elapsed=elapsed+1;if(elapsed>100)$fatal(1,"ready");end
            restore_regs=value;core_restore=1;req_valid=1;@(negedge clk);req_valid=0;
            while(!rsp_valid)begin @(negedge clk);elapsed=elapsed+1;if(elapsed>100)$fatal(1,"response");end
            if(rsp_error!==fail||(!fail&&rsp_regs!==value))
                $fatal(1,"composite expected %h err %b actual %h err %b",value,fail,rsp_regs,rsp_error);
            rsp_ready=1;@(negedge clk);rsp_ready=0;
        end
    endtask
    localparam [159:0] BASE={128'h000400008000000001ff000000000000,32'd7};
    initial begin #100000;$fatal(1,"watchdog");end
    initial begin
        repeat(2)@(negedge clk);reset=0;
        wait(req_ready);@(negedge clk);
        transact(BASE|(160'd1<<156)|(160'd3<<158),0);
        transact(BASE|(160'd1<<157)|(160'd1<<158),0);
        transact(BASE,0);
        if(core_write_valid||load_valid)$fatal(1,"restore touched live memory");
        transact(BASE|(160'd1<<155),1);
        $display("PASS composite checkpoint round-trips wait/stop and IRQ/NMI independently, rejects reserved bits");
        $finish;
    end
endmodule
