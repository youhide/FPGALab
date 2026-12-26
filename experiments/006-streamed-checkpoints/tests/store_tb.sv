`timescale 1ns/1ps
module store_tb;
    localparam SLOTS=4,WORDS=4096,ADDR_BITS=$clog2((SLOTS+1)*WORDS);
    reg clk=0,reset=1,cmd_valid=0,cmd_write=0,abort=0,in_valid=0,out_ready=0,inject_error=0;
    reg [1:0] cmd_slot=0;
    reg [31:0] cmd_tag=0,in_word=0,error_index=137;
    wire cmd_ready,done,failed,in_ready,out_valid,mem_req_valid,mem_req_write,mem_req_ready,mem_rsp_valid,mem_rsp_error,mem_rsp_ready;
    wire [31:0] out_word,out_tag,mem_wdata,mem_rdata;
    wire [ADDR_BITS-1:0] mem_addr;
    checkpoint_store dut(clk,reset,cmd_valid,cmd_write,cmd_slot,cmd_tag,cmd_ready,abort,done,failed,
        in_valid,in_word,in_ready,out_valid,out_word,out_tag,out_ready,mem_req_valid,mem_req_write,
        mem_addr,mem_wdata,mem_req_ready,mem_rsp_valid,mem_rsp_error,mem_rdata,mem_rsp_ready);
    memory_model mem(clk,reset,mem_req_valid,mem_req_write,mem_addr,mem_wdata,mem_req_ready,
        mem_rsp_valid,mem_rsp_error,mem_rdata,mem_rsp_ready,inject_error,error_index);
    always #5 clk=~clk;
    integer writes=0,reads=0,stalls=0,outputs=0,completed=0,failed_ops=0;
    integer i,j;
    reg stalled=0,out_stalled=0;
    reg[ADDR_BITS+32:0] previous_request;
    reg[63:0] previous_output;
    always @(posedge clk)begin
        if(reset)begin stalled<=0;out_stalled<=0;end
        else begin
            for(i=0;i<SLOTS;i=i+1)begin
                if(dut.banks[i]==dut.free_bank)$fatal(1,"staging bank aliased");
                for(j=i+1;j<SLOTS;j=j+1)if(dut.banks[i]==dut.banks[j])$fatal(1,"slot mapping aliased");
            end
            if(stalled&&!abort&&(!mem_req_valid||{mem_req_write,mem_addr,mem_wdata}!==previous_request))
                $fatal(1,"memory request changed under backpressure");
            stalled<=mem_req_valid&&!mem_req_ready&&!abort;
            if(mem_req_valid&&!mem_req_ready)begin stalls=stalls+1;previous_request<={mem_req_write,mem_addr,mem_wdata};end
            if(mem_req_valid&&mem_req_ready)begin
                if(mem_req_write)writes=writes+1;else reads=reads+1;
            end
            if(out_stalled&&!abort&&(!out_valid||{out_tag,out_word}!==previous_output))$fatal(1,"read stream changed under backpressure");
            out_stalled<=out_valid&&!out_ready&&!abort;
            if(out_valid&&!out_ready)previous_output<={out_tag,out_word};
            if(out_valid&&out_ready)outputs=outputs+1;
        end
    end
    function automatic [31:0] pattern(input [31:0] tag,input integer index);
        pattern=(tag*32'h9e3779b9)^(32'(index)*32'h045d9f3b);
    endfunction
    task automatic begin_command(input wr,input[1:0] slot,input[31:0] tag);
        begin
            @(negedge clk);reset=0;#1;
            if(!cmd_ready)$fatal(1,"command while busy");
            cmd_valid=1;cmd_write=wr;cmd_slot=slot;cmd_tag=tag;
            @(posedge clk);#1;
            @(negedge clk);cmd_valid=0;
        end
    endtask
    task automatic finish_command(input expected_failure);
        integer clocks;
        begin
            clocks=0;
            while(!done)begin
                @(posedge clk);#1;clocks=clocks+1;
                if(clocks>1000)$fatal(1,"completion timeout");
            end
            if(failed!==expected_failure||!cmd_ready)$fatal(1,"unexpected completion");
            if(failed)failed_ops=failed_ops+1;else completed=completed+1;
        end
    endtask
    task automatic write_prefix(input[31:0] tag,input integer count);
        integer j,clocks;
        begin
            for(j=0;j<count;j=j+1)begin
                // Producer backpressure between selected words.
                if(j%17==0)begin repeat(2)@(negedge clk);end
                clocks=0;
                while(!in_ready)begin @(negedge clk);clocks=clocks+1;
                    if(clocks>1000)$fatal(1,"input timeout");
                end
                in_valid=1;in_word=pattern(tag,j);
                @(posedge clk);#1;@(negedge clk);in_valid=0;
            end
        end
    endtask
    task automatic save(input[1:0] slot,input[31:0] tag);
        begin begin_command(1,slot,tag);write_prefix(tag,WORDS);finish_command(0);end
    endtask
    task automatic read_prefix(input[31:0] tag,input integer count);
        integer j,clocks;
        begin
            for(j=0;j<count;j=j+1)begin
                clocks=0;
                while(!out_valid)begin @(negedge clk);clocks=clocks+1;
                    if(clocks>1000)$fatal(1,"output timeout");
                end
                if(out_tag!==tag||out_word!==pattern(tag,j))$fatal(1,"read mismatch tag %d word %d",tag,j);
                // Hold a valid word across several cycles; monitor tests stability.
                if(j%13==0)repeat(3)@(negedge clk);
                out_ready=1;@(posedge clk);#1;@(negedge clk);out_ready=0;
            end
        end
    endtask
    task automatic load(input[1:0] slot,input[31:0] tag);
        begin begin_command(0,slot,0);read_prefix(tag,WORDS);finish_command(0);end
    endtask
    task automatic abort_pending;
        integer clocks;
        begin
            clocks=0;
            while(!mem_rsp_ready)begin @(negedge clk);clocks=clocks+1;
                if(clocks>1000)$fatal(1,"abort was not in flight");
            end
            abort=1;@(posedge clk);#1;@(negedge clk);abort=0;
            finish_command(1);
        end
    endtask
    initial begin
        @(posedge clk);#1;
        begin_command(0,0,0);finish_command(1); // uninitialized
        save(0,11);save(1,22);save(2,33);save(3,44);
        load(0,11);load(1,22);load(2,33);load(3,44);
        // Replace a full bank, then prove the neighboring mappings survived.
        save(1,55);load(1,55);load(0,11);
        // Partial write aborted with an acknowledged request still pending.
        begin_command(1,1,66);write_prefix(66,193);abort_pending();load(1,55);
        // Error while writing the shared staging bank, old published mapping remains.
        inject_error=1;begin_command(1,2,77);write_prefix(77,138);finish_command(1);inject_error=0;
        load(2,33);
        // Error on the final word is still not a commit.
        error_index=WORDS-1;inject_error=1;
        begin_command(1,1,111);write_prefix(111,WORDS);finish_command(1);inject_error=0;
        load(1,55);error_index=137;
        // Cancellation during final acknowledgment must also preserve the old version,
        // even if external memory physically completed the staging write.
        begin_command(1,1,112);write_prefix(112,WORDS);abort_pending();load(1,55);
        // Reading an incomplete result after an error must fail; later load succeeds.
        inject_error=1;begin_command(0,3,0);read_prefix(44,137);finish_command(1);inject_error=0;
        load(3,44);
        // Abort a read while its next memory response is in flight.
        begin_command(0,0,0);read_prefix(11,11);abort_pending();load(0,11);
        // Retry save after errors and cancellation; check all four banks.
        save(2,88);load(2,88);load(1,55);load(3,44);
        // Synchronous reset invalidates all logical slots, not external RAM.
        @(negedge clk);reset=1;@(posedge clk);#1;
        begin_command(0,2,0);finish_command(1);
        save(2,99);load(2,99);
        $display("PASS: %0d successful commands, %0d rejected/aborted; %0d writes, %0d reads, %0d validated output words, %0d backpressure cycles",
            completed,failed_ops,writes,reads,outputs,stalls);
        $finish;
    end
endmodule
