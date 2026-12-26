`timescale 1ns/1ps
module replay_tb;
    localparam WORDS=4096,ADDR_BITS=$clog2(5*WORDS);
    reg clk=0,reset=1,valid=0,correction_player=0,inject_error=0;
    reg[1:0] op=0,p1=0,p2=0,correction_input=0;
    reg[31:0] correction_frame=0,error_index=137;
    wire ready,done,rejected,fault,publish;
    wire[31:0] published_frame,store_tag,store_out_tag,core_rsp_frame;
    wire store_valid,store_write,store_ready,store_done,store_failed,store_abort;
    wire[1:0] store_slot,core_op;
    wire[3:0] core_inputs;
    wire core_req_valid,core_req_ready,core_rsp_valid,core_rsp_ready,core_rsp_error;
    wire export_valid,export_ready,import_valid,import_ready;
    wire[31:0] export_word,import_word;
    wire mem_req_valid,mem_req_write,mem_req_ready,mem_rsp_valid,mem_rsp_error,mem_rsp_ready;
    wire[ADDR_BITS-1:0] mem_addr;
    wire[31:0] mem_wdata,mem_rdata;
    streamed_rollback ctrl(clk,reset,valid,op,p1,p2,correction_frame,correction_player,correction_input,
        ready,done,rejected,fault,publish,published_frame,
        store_valid,store_write,store_slot,store_tag,store_ready,store_done,store_failed,store_out_tag,store_abort,
        core_req_valid,core_req_ready,core_op,core_inputs,core_rsp_valid,core_rsp_ready,core_rsp_error,core_rsp_frame);
    checkpoint_store store(clk,reset,store_valid,store_write,store_slot,store_tag,store_ready,
        store_abort,store_done,store_failed,export_valid,export_word,export_ready,
        import_valid,import_word,store_out_tag,import_ready,
        mem_req_valid,mem_req_write,mem_addr,mem_wdata,mem_req_ready,mem_rsp_valid,mem_rsp_error,mem_rdata,mem_rsp_ready);
    memory_model ram(clk,reset,mem_req_valid,mem_req_write,mem_addr,mem_wdata,mem_req_ready,
        mem_rsp_valid,mem_rsp_error,mem_rdata,mem_rsp_ready,inject_error,error_index);
    word_core core(clk,reset,core_req_valid,core_req_ready,core_op,core_inputs,
        core_rsp_valid,core_rsp_error,core_rsp_ready,core_rsp_frame,
        export_valid,export_word,export_ready,import_valid,import_word,import_ready);
    always #5 clk=~clk;

    reg[31:0] expected[0:WORDS-1];
    reg[3:0] history[0:63];
    integer present=0,successes=0,rejections=0,compared=0,stores=0,loads=0,steps=0;
    integer i,f,ia,ib,max_cycles=0;
    always @(posedge clk)if(!reset)begin
        if(store_valid&&store_ready)begin if(store_write)stores=stores+1;else loads=loads+1;end
        if(core_req_valid&&core_req_ready&&core_op==0)steps=steps+1;
    end

    task automatic compare_state;
        begin
            for(i=0;i<WORDS;i=i+1)expected[i]=i==0?0:32'(i)*32'h9e3779b9;
            for(f=0;f<present;f=f+1)begin
                ia=1+f%(WORDS-1);ib=1+(f+17)%(WORDS-1);
                expected[ia]=expected[ia]^{28'd0,history[f]}^(f+1);
                expected[ib]=expected[ib]+{28'd0,history[f]}+f;
                expected[0]=f+1;
            end
            for(i=0;i<WORDS;i=i+1)begin
                if(core.ram[core.active*WORDS+i]!==expected[i])$fatal(1,"core mismatch frame %d word %d",present,i);
                compared=compared+1;
            end
            if(published_frame!==32'(present))$fatal(1,"published frame mismatch");
        end
    endtask

    task automatic command(input[1:0] operation,a,b,input[31:0] target,input player,
        input[1:0] buttons,input expected_failure,input expected_fault);
        integer cycles;
        reg[31:0] previous;
        begin
            @(negedge clk);reset=0;#1;
            if(!ready)$fatal(1,"not ready");
            previous=published_frame;
            valid=1;op=operation;p1=a;p2=b;correction_frame=target;
            correction_player=player;correction_input=buttons;
            @(posedge clk);#1;cycles=1;
            while(!done)begin
                if(publish||published_frame!==previous||ready||fault)$fatal(1,"partial state exposed");
                @(negedge clk);valid=0;
                @(posedge clk);#1;cycles=cycles+1;
                if(cycles>300000)$fatal(1,"test timeout");
            end
            if(rejected!==expected_failure||fault!==expected_fault||publish===expected_failure||
                ready===expected_fault)$fatal(1,"unexpected command result");
            if(cycles>max_cycles)max_cycles=cycles;
            if(expected_failure)rejections=rejections+1;else successes=successes+1;
        end
    endtask
    task automatic advance(input[1:0] a,b);
        begin
            history[present]={b,a};present=present+1;
            command(1,a,b,0,0,0,0,0);compare_state();
        end
    endtask
    task automatic correct(input integer f,input player,input[1:0] buttons);
        begin
            if(player)history[f][3:2]=buttons;else history[f][1:0]=buttons;
            command(2,0,0,f,player,buttons,0,0);compare_state();
        end
    endtask

    integer n;
    initial begin
        @(posedge clk);#1;compare_state();
        command(2,0,0,0,0,0,1,0);compare_state();
        for(n=0;n<4;n=n+1)advance(n[1:0],(n+1)%4);
        correct(0,1,2); // deepest correction
        correct(2,0,3); // regenerated checkpoint, correction of corrected timeline
        advance(2,1); // evicts earliest frame
        command(2,0,0,0,0,3,1,0);compare_state();
        correct(1,0,2);
        for(n=0;n<3;n=n+1)advance(n[1:0],2);
        correct(7,1,1);
        // Inject a read error mid restore. Core must retain old active bank;
        // the incomplete staged image must not become active or be published.
        inject_error=1;
        command(2,0,0,7,0,1,1,1);compare_state();inject_error=0;
        @(negedge clk);reset=1;valid=0;@(posedge clk);#1;present=0;compare_state();
        advance(1,2);
        // Failure exporting the current frame must not issue a game step.
        inject_error=1;
        command(1,3,3,0,0,0,1,1);compare_state();inject_error=0;
        @(negedge clk);reset=1;valid=0;@(posedge clk);#1;present=0;compare_state();
        advance(3,1);
        $display("PASS: %0d successful commands, %0d rejected/faulted, %0d exact word comparisons, %0d store writes, %0d restores, %0d core steps",
            successes,rejections,compared,stores,loads,steps);
        $display("Max host command: %0d simulated edges; partial import/export quarantine and reset recovery passed",max_cycles);
        $finish;
    end
endmodule
