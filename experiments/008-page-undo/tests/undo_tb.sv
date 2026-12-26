`timescale 1ns/1ps
module undo_tb;
    localparam WORDS=4096,PAGES=128,PAGE_WORDS=32,WINDOW=4,ADDR_BITS=$clog2((WINDOW+1)*WORDS);
    reg clk=0,reset=1,valid=0,inject_error=0;
    reg[1:0] op=0;
    reg[11:0] write_address=0;
    reg[31:0] write_data=0,target_frame=0,error_index=137;
    wire ready,done,rejected,fault,frame_open,req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    wire[31:0] published_frame,wdata,rdata;
    wire[ADDR_BITS-1:0] addr;
    page_undo dut(clk,reset,valid,op,write_address,write_data,target_frame,
        ready,done,rejected,fault,frame_open,published_frame,
        req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
    memory_model mem(clk,reset,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready,inject_error,error_index);
    always #5 clk=~clk;
    integer log_writes=0,live_writes=0,log_reads=0,live_reads=0,compared=0;
    integer completed=0,rejected_ops=0,frames=0,rewinds=0;
    integer sparse_log_words,sparse_frames,f,dense_begin,empty_begin;
    reg[31:0] oracle[0:WORDS-1],snapshots[0:WINDOW*WORDS-1];
    integer i,n,present=0;
    reg failed_stall=0;
    reg[ADDR_BITS+32:0] payload;
    always @(posedge clk)if(!reset)begin
        if(failed_stall&&(!req_valid||{req_write,addr,wdata}!==payload))$fatal(1,"request changed under stall");
        failed_stall<=req_valid&&!req_ready;
        if(req_valid&&!req_ready)payload<={req_write,addr,wdata};
        if(req_valid&&req_ready)begin
            if(addr>=WORDS)begin if(req_write)log_writes=log_writes+1;else log_reads=log_reads+1;end
            else begin if(req_write)live_writes=live_writes+1;else live_reads=live_reads+1;end
        end
    end

    task automatic compare_memory;
        begin
            for(i=0;i<WORDS;i=i+1)begin
                if(mem.ram[i]!==oracle[i])$fatal(1,"memory mismatch frame %d word %d",present,i);
                compared=compared+1;
            end
            if(published_frame!==32'(present))$fatal(1,"published frame mismatch");
        end
    endtask
    task automatic command(input[1:0] operation,input[11:0] address,input[31:0] value,target,
        input expected_rejected,expected_fault);
        integer cycles;
        reg[31:0] previous;
        begin
            @(negedge clk);reset=0;#1;
            if(!ready)$fatal(1,"not ready");
            previous=published_frame;
            valid=1;op=operation;write_address=address;write_data=value;target_frame=target;
            @(posedge clk);#1;cycles=1;
            while(!done)begin
                if(published_frame!==previous||ready||fault)$fatal(1,"intermediate frame published");
                @(negedge clk);valid=0;
                @(posedge clk);#1;cycles=cycles+1;
                if(cycles>250000)$fatal(1,"operation timeout");
            end
            if(rejected!==expected_rejected||fault!==expected_fault||ready===expected_fault)
                $fatal(1,"unexpected operation result");
            if(rejected)rejected_ops=rejected_ops+1;else completed=completed+1;
        end
    endtask

    task automatic begin_frame;
        begin
            for(i=0;i<WORDS;i=i+1)snapshots[(present%WINDOW)*WORDS+i]=oracle[i];
            command(0,0,0,0,0,0);
        end
    endtask
    task automatic write_word(input[11:0] address,input[31:0] value);
        begin
            command(1,address,value,0,0,0);oracle[address]=value;
        end
    endtask
    task automatic finish_frame;
        begin
            command(2,0,0,0,0,0);present=present+1;frames=frames+1;compare_memory();
        end
    endtask
    task automatic rewind(input integer target);
        begin
            command(3,0,0,target,0,0);
            for(i=0;i<WORDS;i=i+1)oracle[i]=snapshots[(target%WINDOW)*WORDS+i];
            present=target;rewinds=rewinds+1;compare_memory();
        end
    endtask

    initial begin
        @(posedge clk);#1;
        for(i=0;i<WORDS;i=i+1)begin oracle[i]=32'(i)*32'h9e3779b9;mem.ram[i]=oracle[i];end
        compare_memory();
        command(1,0,7,0,1,0); // write without opening
        command(3,0,0,0,1,0); // current frame is not a rewind
        for(n=0;n<8;n=n+1)begin
            begin_frame();
            write_word(12'(n),100+n);
            write_word(12'(n),900+n); // repeated write, same before-image
            write_word(12'(32+n),400+n);
            if(n==2)command(3,0,0,1,1,0); // rewind while frame open
            finish_frame();
        end
        rewind(4); // all four retained frames in reverse order
        command(3,0,0,3,1,0); // evicted
        for(n=0;n<3;n=n+1)begin
            begin_frame();write_word(12'(n+64),700+n);write_word(12'(n+65),800+n);finish_frame();
        end
        rewind(5);
        sparse_log_words=log_writes;sparse_frames=frames;
        if(sparse_log_words!=(8*2+3)*PAGE_WORDS)$fatal(1,"sparse page copy count");
        $display("SPARSE: %0d committed frames, %0d logged words vs %0d full-copy words, %0d rewinds",
            sparse_frames,sparse_log_words,sparse_frames*WORDS,rewinds);
        empty_begin=log_writes;
        begin_frame();finish_frame();
        if(log_writes!=empty_begin)$fatal(1,"empty frame copied memory");
        rewind(5);
        // Worst case: one write in every page. Exactly one full before-image.
        dense_begin=log_writes;
        begin_frame();
        for(f=0;f<PAGES;f=f+1)write_word(12'(f*PAGE_WORDS),32'hdeadcafe^f);
        finish_frame();
        if(log_writes-dense_begin!=WORDS)$fatal(1,"dense page copy count");
        rewind(5);
        $display("DENSE: %0d logged words, expected %0d",log_writes-dense_begin,WORDS);
        // Fail a before-image read in a fresh page. No state write may occur.
        begin_frame();inject_error=1;
        command(1,12'd137,32'h12345678,0,1,1);inject_error=0;
        compare_memory();
        @(negedge clk); reset=1; valid=0;@(posedge clk);#1;
        if(published_frame!=0||fault||frame_open)$fatal(1,"metadata reset failed");
        // Reset clears history metadata, not memory. Reinitialize core state
        // explicitly before resuming frame execution.
        present=0;
        for(i=0;i<WORDS;i=i+1)begin oracle[i]=32'(i)*32'h9e3779b9;mem.ram[i]=oracle[i];end
        command(3,0,0,32'hffff_ffff,1,0);
        begin_frame();write_word(7,99);finish_frame();
        // An undo may already have restored part of a page when memory fails:
        // fault must hold the published frame and block further operations,
        // never misleading the host into treating partial memory as committed.
        begin_frame();write_word(137,42);finish_frame();
        inject_error=1;command(3,0,0,1,1,1);inject_error=0;
        if(published_frame!=2||!fault||ready)$fatal(1,"undo fault published historical frame");
        @(negedge clk);reset=1;valid=0;@(posedge clk);#1;
        present=0;
        for(i=0;i<WORDS;i=i+1)begin oracle[i]=32'(i)*32'h9e3779b9;mem.ram[i]=oracle[i];end
        begin_frame();write_word(0,33);finish_frame();
        $display("PASS: %0d successful commands, %0d rejected/faulted, %0d exact word checks, %0d log writes, %0d log reads",
            completed,rejected_ops,compared,log_writes,log_reads);
        $finish;
    end
endmodule
