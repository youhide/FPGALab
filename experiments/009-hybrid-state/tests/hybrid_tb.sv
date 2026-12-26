`timescale 1ns/1ps
module hybrid_tb;
    localparam[127:0] INITIAL={32'h10203040,32'h12345678,32'h00000001,32'd0};
    localparam WORDS=4096,ADDR_BITS=$clog2(5*WORDS);
    reg clk=0,reset=1,valid=0,correction_player=0,inject_error=0;
    reg[1:0] op=0,p1=0,p2=0,correction_input=0;
    reg[31:0] correction_frame=0,error_index=137;
    wire ready,done,rejected,fault,publish;
    wire[127:0] published_regs,core_restore_regs,core_rsp_regs;
    wire undo_valid,undo_ready,undo_done,undo_rejected,undo_fault,frame_open;
    wire[1:0] undo_op;
    wire[11:0] undo_address,core_write_address;
    wire[31:0] undo_data,undo_target,memory_frame,core_write_data;
    wire core_req_valid,core_req_ready,core_restore,core_rsp_valid,core_rsp_ready,core_rsp_error;
    wire[3:0] core_inputs;
    wire core_write_valid,core_write_ready,core_write_done,core_write_error;
    wire req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    wire[ADDR_BITS-1:0] addr;
    wire[31:0] wdata,rdata;
    hybrid_rollback #(.INITIAL_REGS(INITIAL)) ctrl(clk,reset,valid,op,p1,p2,correction_frame,correction_player,correction_input,
        ready,done,rejected,fault,publish,published_regs,undo_valid,undo_op,undo_address,undo_data,undo_target,
        undo_ready,undo_done,undo_rejected,undo_fault,memory_frame,core_req_valid,core_req_ready,core_restore,
        core_inputs,core_restore_regs,core_rsp_valid,core_rsp_ready,core_rsp_error,core_rsp_regs,
        core_write_valid,core_write_ready,core_write_address,core_write_data,core_write_done,core_write_error);
    page_undo memory_history(clk,reset,undo_valid,undo_op,undo_address,undo_data,undo_target,undo_ready,undo_done,
        undo_rejected,undo_fault,frame_open,memory_frame,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
    memory_model mem(clk,reset,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready,inject_error,error_index);
    register_core core(clk,reset,core_req_valid,core_restore,core_inputs,core_restore_regs,core_req_ready,
        core_rsp_valid,core_rsp_error,core_rsp_ready,core_rsp_regs,core_write_valid,core_write_ready,core_write_done,
        core_write_error,core_write_address,core_write_data);
    always #5 clk=~clk;

    reg[31:0] oracle[0:WORDS-1];
    reg[3:0] history[0:63];
    integer present=0,passed=0,failures=0,compared=0,register_checks=0,log_writes=0,log_reads=0;
    integer i,f,base,n;
    reg[31:0] seed=32'h38fae017;
    reg[31:0] rng,acc,flags;
    always @(posedge clk)if(!reset&&req_valid&&req_ready&&addr>=WORDS)begin
        if(req_write)log_writes=log_writes+1;else log_reads=log_reads+1;
    end
    task automatic initialize_memory;
        begin
            for(i=0;i<WORDS;i=i+1)mem.ram[i]=32'(i)*32'h9e3779b9;
        end
    endtask
    task automatic compare_state;
        begin
            rng=32'h12345678;acc=1;flags=32'h10203040;
            for(i=0;i<WORDS;i=i+1)oracle[i]=32'(i)*32'h9e3779b9;
            for(f=0;f<present;f=f+1)begin
                rng=(rng<<1)|((rng[31]^rng[21]^rng[1]^rng[0])?32'd1:32'd0);
                acc=acc+rng+{28'd0,history[f]};
                flags=((flags<<1)|(flags>>31))^{28'd0,history[f]};
                base=(f%128)*32;
                oracle[base]=acc^rng;oracle[base+5]=flags^f;
            end
            if(published_regs!=={flags,rng,acc,32'(present)}||core.state!==published_regs||memory_frame!=present)
                $fatal(1,"register state mismatch at %d",present);
            register_checks=register_checks+1;
            for(i=0;i<WORDS;i=i+1)begin
                if(mem.ram[i]!==oracle[i])$fatal(1,"RAM mismatch at frame %d word %d",present,i);
                compared=compared+1;
            end
        end
    endtask
    task automatic command(input[1:0] operation,a,b,input[31:0] target,input player,
        input[1:0] correction,input expected_fail,expected_fault);
        integer cycles;reg[127:0] previous;
        begin
            @(negedge clk);reset=0;#1;
            if(!ready)$fatal(1,"not ready");
            previous=published_regs;
            valid=1;op=operation;p1=a;p2=b;correction_frame=target;correction_player=player;correction_input=correction;
            @(posedge clk);#1;cycles=1;
            while(!done)begin
                if(publish||published_regs!==previous||ready||fault)$fatal(1,"intermediate state escaped");
                @(negedge clk);valid=0;@(posedge clk);#1;cycles=cycles+1;
                if(cycles>20000)$fatal(1,"command timeout");
            end
            if(rejected!==expected_fail||fault!==expected_fault||publish===expected_fail||ready===expected_fault)
                $fatal(1,"command failed");
            if(expected_fail)failures=failures+1;else passed=passed+1;
        end
    endtask
    task automatic advance(input[1:0] a,b);
        begin history[present]={b,a};present=present+1;command(1,a,b,0,0,0,0,0);compare_state();end
    endtask
    task automatic correct(input integer f,input player,input[1:0] correction);
        begin
            if(player)history[f][3:2]=correction;else history[f][1:0]=correction;
            command(2,0,0,f,player,correction,0,0);compare_state();
        end
    endtask
    initial begin
        @(posedge clk);#1;initialize_memory();compare_state();
        command(2,0,0,0,0,0,1,0);compare_state();
        for(n=0;n<4;n=n+1)advance(n[1:0],(n+2)%4);
        correct(0,0,3);
        correct(1,1,2);
        advance(1,2);
        command(2,0,0,0,1,0,1,0);compare_state();
        correct(1,0,2);
        for(n=0;n<3;n=n+1)advance(n[1:0],2);
        correct(6,1,1);
        // Repeated deterministic corrections at mixed depths and players.
        for(n=0;n<16;n=n+1)begin
            seed=seed^(seed<<13);seed=seed^(seed>>17);seed=seed^(seed<<5);
            advance(seed[1:0],seed[3:2]);
            correct(present-1-(seed[5:4]),seed[6],seed[8:7]);
            if(n%3==0)correct(present-4,1-seed[6],seed[10:9]);
        end
        command(2,0,0,present,0,1,1,0);compare_state();
        // Reset, advance to page 4 then inject an error in the first
        // before-image copy; neither register state nor RAM can be advanced.
        @(negedge clk);reset=1;valid=0;@(posedge clk);#1;present=0;initialize_memory();compare_state();
        for(n=0;n<4;n=n+1)advance(1,2);
        inject_error=1;
        command(1,3,3,0,0,0,1,1);inject_error=0;
        if(published_regs!==core.state||published_regs[31:0]!=4)$fatal(1,"fault leaked registers");
        for(i=0;i<WORDS;i=i+1)if(mem.ram[i]!==oracle[i])$fatal(1,"fault leaked write");
        @(negedge clk);reset=1;valid=0;@(posedge clk);#1;present=0;initialize_memory();compare_state();
        advance(2,1);
        $display("PASS: %0d successful commands, %0d rejected/faulted, %0d register comparisons, %0d exact RAM word comparisons",
            passed,failures,register_checks,compared);
        $display("LOG: %0d page log writes, %0d reads; partial capture fault isolation and recovery passed",log_writes,log_reads);
        $finish;
    end
endmodule
