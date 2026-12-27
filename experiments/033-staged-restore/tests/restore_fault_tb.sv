`timescale 1ns/1ps
module restore_fault_tb;
    reg clk=0,reset=1,valid=0;
    reg [1:0] op=0;
    reg [31:0] correction_frame=0;
    reg [255:0] fault_mask=0;
    reg inject_error=0;
    wire ready,done,rejected,fault,publish,undo_valid,core_req_valid,core_restore,core_rsp_ready;
    wire [255:0] published_regs,core_restore_regs;
    wire [1:0] undo_op;
    wire [31:0] undo_target;
    reg undo_done=0;
    reg [31:0] memory_frame=0;
    reg rsp_valid=0,rsp_error=0;
    reg [255:0] core_state=0,rsp_regs=0;
    hybrid_rollback #(.REG_BITS(256)) dut(.clk(clk),.reset(reset),.valid(valid),.op(op),.p1(2'd0),.p2(2'd0),
        .correction_frame(correction_frame),.correction_player(1'b0),.correction_input(2'd0),
        .ready(ready),.done(done),.rejected(rejected),.fault(fault),.publish(publish),.published_regs(published_regs),
        .undo_valid(undo_valid),.undo_op(undo_op),.undo_address(),.undo_data(),.undo_target(undo_target),
        .undo_ready(1'b1),.undo_done(undo_done),.undo_rejected(1'b0),.undo_fault(1'b0),.memory_frame(memory_frame),
        .core_req_valid(core_req_valid),.core_req_ready(!rsp_valid),.core_restore(core_restore),.core_inputs(),
        .core_restore_regs(core_restore_regs),.core_rsp_valid(rsp_valid),.core_rsp_ready(core_rsp_ready),
        .core_rsp_error(rsp_error),.core_rsp_regs(rsp_regs),.core_write_valid(1'b0),.core_write_ready(),
        .core_write_address(12'd0),.core_write_data(32'd0),.core_write_done(),.core_write_error());
    always #5 clk=~clk;
    always @(posedge clk)begin
        if(reset)begin undo_done<=0;memory_frame<=0;core_state<=0;rsp_regs<=0;rsp_valid<=0;rsp_error<=0;end
        else begin
            undo_done<=undo_valid;
            if(undo_valid)case(undo_op)
                2:memory_frame<=memory_frame+1;
                3:memory_frame<=undo_target;
                default:begin end
            endcase
            if(rsp_valid&&core_rsp_ready)rsp_valid<=0;
            else if(core_req_valid&&!rsp_valid)begin
                rsp_valid<=1;
                rsp_error<=core_restore&&inject_error;
                if(core_restore)begin rsp_regs<=core_restore_regs^fault_mask;core_state<=core_restore_regs^fault_mask;end
                else begin rsp_regs<=core_state+256'd1;core_state<=core_state+256'd1;end
            end
        end
    end
    task automatic command(input[1:0] operation,input expected_failure);
        integer cycles;
        reg[255:0] previous;
        begin
            @(negedge clk);if(!ready)$fatal(1,"not ready");
            previous=published_regs;op=operation;valid=1;
            @(posedge clk);#1;cycles=0;
            while(!done)begin
                if(publish||published_regs!==previous||ready||fault)$fatal(1,"in-flight state escaped");
                @(negedge clk);valid=0;@(posedge clk);#1;cycles=cycles+1;
                if(cycles>200)$fatal(1,"timeout");
            end
            if(expected_failure)begin
                if(!rejected||!fault||ready||publish||published_regs!==previous)$fatal(1,"bad restore escaped");
            end else if(rejected||fault||!ready||!publish)$fatal(1,"valid command failed");
            @(negedge clk);valid=0;
        end
    endtask
    integer k;
    initial begin
        for(k=0;k<9;k=k+1)begin
            reset=1;repeat(3)@(negedge clk);reset=0;
            fault_mask=0;inject_error=0;
            command(1,0);command(1,0);
            // Eight independent corrupted 32-bit words, including the frame word.
            if(k<8)fault_mask=256'd1<<(k*32+31);else inject_error=1;
            command(2,1);
            if(published_regs!=2)$fatal(1,"published checkpoint changed");
            repeat(5)@(negedge clk);
            if(!fault||ready||publish||published_regs!=2)$fatal(1,"fault not sticky");
        end
        $display("PASS: all eight corrupted restore words and explicit response error quarantined, prior public state preserved");
        $finish;
    end
endmodule
