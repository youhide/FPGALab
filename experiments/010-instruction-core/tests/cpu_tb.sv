`timescale 1ns/1ps
module cpu_tb;
    localparam WORDS=4096,ADDR_BITS=$clog2(5*WORDS);
    reg clk=0,reset=1,valid=0,correction_player=0,inject_error=0;
    reg[1:0] op=0,p1=0,p2=0,correction_input=0;
    reg[31:0] correction_frame=0,error_index=0;
    wire ready,done,rejected,fault,publish;
    wire[255:0] published_regs,core_restore_regs,core_rsp_regs;
    wire undo_valid,undo_ready,undo_done,undo_rejected,undo_fault,frame_open;
    wire[1:0] undo_op;
    wire[11:0] undo_address,core_write_address,load_addr;
    wire[31:0] undo_data,undo_target,memory_frame,core_write_data,load_data;
    wire core_req_valid,core_req_ready,core_restore,core_rsp_valid,core_rsp_ready,core_rsp_error;
    wire[3:0] core_inputs;
    wire core_write_valid,core_write_ready,core_write_done,core_write_error,load_valid,load_ready,load_rsp_valid,load_error,load_rsp_ready;
    wire a_valid,a_write,a_ready,a_rsp_valid,a_error,a_rsp_ready;
    wire[ADDR_BITS-1:0] a_addr,addr;
    wire[31:0] a_wdata,a_rdata,wdata,rdata;
    wire req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    hybrid_rollback #(.REG_BITS(256),.INITIAL_REGS(256'd0)) ctrl(clk,reset,valid,op,p1,p2,correction_frame,correction_player,correction_input,
        ready,done,rejected,fault,publish,published_regs,undo_valid,undo_op,undo_address,undo_data,undo_target,
        undo_ready,undo_done,undo_rejected,undo_fault,memory_frame,core_req_valid,core_req_ready,core_restore,
        core_inputs,core_restore_regs,core_rsp_valid,core_rsp_ready,core_rsp_error,core_rsp_regs,
        core_write_valid,core_write_ready,core_write_address,core_write_data,core_write_done,core_write_error);
    page_undo undo(clk,reset,undo_valid,undo_op,undo_address,undo_data,undo_target,undo_ready,undo_done,
        undo_rejected,undo_fault,frame_open,memory_frame,a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rdata,a_rsp_ready);
    memory_arbiter #(.ADDR_BITS(ADDR_BITS)) arb(clk,reset,a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rsp_ready,a_rdata,
        load_valid,load_addr,load_ready,load_rsp_valid,load_error,load_rsp_ready,load_data,
        req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rsp_ready,rdata);
    memory_model mem(clk,reset,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready,inject_error,error_index);
    tiny_cpu cpu(clk,reset,core_req_valid,core_restore,core_inputs,core_restore_regs,core_req_ready,
        core_rsp_valid,core_rsp_error,core_rsp_ready,core_rsp_regs,
        core_write_valid,core_write_ready,core_write_done,core_write_error,core_write_address,core_write_data,
        load_valid,load_ready,load_rsp_valid,load_error,load_rsp_ready,load_addr,load_data);
    always #5 clk=~clk;
    integer file,rc,operation,a,b,player,mask,exp_rejected,i,cycles,commands=0,comparisons=0,words_checked=0,loads=0,undo_writes=0;
    reg[31:0] target,expected_word;
    reg[255:0] expected,previous;
    reg[4095:0] vector_path;
    always @(posedge clk)if(!reset)begin
        if(load_valid&&load_ready)loads=loads+1;
        if(a_valid&&a_ready&&a_write&&a_addr>=WORDS)undo_writes=undo_writes+1;
    end
    task automatic init_memory;
        for(i=0;i<WORDS;i=i+1)mem.ram[i]=32'(i)*32'h9e3779b9;
    endtask
    initial begin
        if(!$value$plusargs("vectors=%s",vector_path))$fatal(1,"missing vectors");
        file=$fopen(vector_path,"r");if(!file)$fatal(1,"cannot open vectors");
        @(posedge clk);#1;init_memory();
        while(!$feof(file))begin
            @(negedge clk);
            rc=$fscanf(file,"%d %d %d %d %d %d %d %h\n",operation,a,b,target,player,mask,exp_rejected,expected);
            if(rc!=8)$fatal(1,"invalid command");
            if(operation==0)begin
                reset=1;valid=0;@(posedge clk);#1;init_memory();
            end else begin
                reset=0;#1;if(!ready)$fatal(1,"not ready");
                previous=published_regs;valid=1;op=operation[1:0];p1=a[1:0];p2=b[1:0];
                correction_frame=target;correction_player=player[0];correction_input=mask[1:0];
                @(posedge clk);#1;cycles=1;
                while(!done)begin
                    if(published_regs!==previous||publish||ready||fault)$fatal(1,"intermediate publish");
                    @(negedge clk);valid=0;@(posedge clk);#1;cycles=cycles+1;
                    if(cycles>50000)$fatal(1,"command timeout");
                end
                if(rejected!==exp_rejected[0]||fault||publish===exp_rejected[0]||!ready)$fatal(1,"unexpected operation");
            end
            if(published_regs!==expected||
                {cpu.flags,cpu.timer,cpu.gpr[3],cpu.gpr[2],cpu.gpr[1],cpu.gpr[0],cpu.pc,cpu.frame}!==expected||
                memory_frame!==expected[31:0])$fatal(1,"register mismatch command %d got %h expected %h",commands,published_regs,expected);
            comparisons=comparisons+1;
            for(i=0;i<WORDS;i=i+1)begin
                rc=$fscanf(file,"%h\n",expected_word);
                if(rc!=1||mem.ram[i]!==expected_word)$fatal(1,"RAM mismatch command %d word %d",commands,i);
                words_checked=words_checked+1;
            end
            commands=commands+1;
        end
        $fclose(file);
        // Restart and inject a failed CPU load. It must trap, and the coordinator
        // must not publish an advanced frame.
        @(negedge clk);reset=1;valid=0;@(posedge clk);#1;init_memory();
        @(negedge clk);reset=0;valid=1;op=1;p1=0;p2=0;inject_error=1;
        @(posedge clk);#1;cycles=1;
        while(!done)begin
            @(negedge clk);valid=0;@(posedge clk);#1;cycles=cycles+1;
            if(cycles>1000)$fatal(1,"fault timeout");
        end
        if(!fault||!rejected||ready||publish||published_regs!==0)$fatal(1,"read fault not isolated");
        $display("PASS: %0d commands, %0d register checks, %0d exact memory words, %0d CPU loads, %0d undo words",
            commands,comparisons,words_checked,loads,undo_writes);
        $display("PASS: CPU memory read fault quarantined before frame publication");
        $finish;
    end
endmodule
