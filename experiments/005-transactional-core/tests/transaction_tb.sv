`timescale 1ns/1ps
module transaction_tb;
    localparam [127:0] INITIAL={24'b0,16'b0,16'b0,6'b0,2'b11,8'd60,8'd80,8'd48,8'd48,32'b0};
    reg clk=0,reset=0,valid=0,correction_player=0;
    reg [1:0] corrupt_response=0;
    reg [1:0] op=0,p1=0,p2=0,correction_input=0;
    reg [31:0] correction_frame=0;
    wire ready,done,rejected,fault,req_valid,req_ready,req_restore,rsp_valid,rsp_ready;
    wire [3:0] req_inputs;
    wire [127:0] published_state,req_checkpoint,rsp_checkpoint;
    transactional_rollback #(.RESET_CHECKPOINT(INITIAL)) ctrl(
        clk,reset,valid,op,p1,p2,correction_frame,correction_player,correction_input,
        ready,done,rejected,fault,published_state,
        req_valid,req_ready,req_restore,req_inputs,req_checkpoint,rsp_valid,rsp_ready,rsp_checkpoint);
    delayed_rally core(clk,reset,req_valid,req_ready,req_restore,req_inputs,req_checkpoint,
        rsp_valid,rsp_ready,rsp_checkpoint,corrupt_response);
    always #5 clk=~clk;

    integer accepted=0,responses=0,stall_cycles=0;
    reg previous_stall=0;
    reg [132:0] stalled_payload;
    always @(posedge clk) begin
        if(reset) previous_stall<=0;
        else begin
            if(previous_stall && (!req_valid || {req_restore,req_inputs,req_checkpoint}!==stalled_payload))
                $fatal(1,"request changed before acceptance");
            previous_stall<=req_valid&&!req_ready;
            if(req_valid&&!req_ready) begin
                stalled_payload<={req_restore,req_inputs,req_checkpoint};
                stall_cycles=stall_cycles+1;
            end
            if(req_valid&&req_ready) accepted=accepted+1;
            if(rsp_valid&&rsp_ready) responses=responses+1;
            if(responses>accepted) $fatal(1,"response without request");
        end
    end

    integer file,rc,operation,a,b,player,mask,expected_rejected,count=0,cycles,max_cycles=0;
    reg [31:0] target;
    reg [127:0] expected,previous;
    reg [4095:0] vector_path;
    initial begin
        if(!$value$plusargs("vectors=%s",vector_path))$fatal(1,"missing vectors");
        file=$fopen(vector_path,"r");if(!file)$fatal(1,"cannot open vectors");
        while(!$feof(file)) begin
            @(negedge clk);
            rc=$fscanf(file,"%d %d %d %d %d %d %d %h\n",operation,a,b,target,player,mask,expected_rejected,expected);
            if(rc!=8)$fatal(1,"invalid vector");
            previous=published_state;
            if(operation==0) begin
                reset=1;valid=0;
                @(posedge clk);#1;
                if(published_state!==expected||done||fault)$fatal(1,"reset failed");
            end else begin
                reset=0;#1;
                if(!ready)$fatal(1,"not ready");
                valid=1;op=operation[1:0];p1=a[1:0];p2=b[1:0];
                correction_frame=target;correction_player=player[0];correction_input=mask[1:0];
                @(posedge clk);#1;cycles=1;
                while(!done) begin
                    if(ready||published_state!==previous||fault)$fatal(1,"output changed while busy");
                    @(negedge clk);valid=1;op=1;p1=3;p2=3;
                    @(posedge clk);#1;cycles=cycles+1;
                    if(cycles>2000)$fatal(1,"test timeout");
                end
                if(published_state!==expected||rejected!==expected_rejected[0]||!ready||fault)
                    $fatal(1,"command %d mismatch: %h expected %h",count,published_state,expected);
                if(cycles>max_cycles)max_cycles=cycles;
            end
            count=count+1;
        end
        if(accepted!=responses||stall_cycles==0)$fatal(1,"handshake coverage");
        $display("PASS: %0d state vectors, %0d accepted requests, %0d responses, %0d backpressure cycles, max command %0d edges",
            count,accepted,responses,stall_cycles,max_cycles);
        // Invalid response must not publish or permit further game commands.
        @(negedge clk);valid=1;op=1;p1=0;p2=0;corrupt_response=1;previous=published_state;
        @(posedge clk);#1;cycles=1;
        while(!done)begin
            @(negedge clk);valid=0;@(posedge clk);#1;cycles=cycles+1;
            if(cycles>100)$fatal(1,"fault test timeout");
        end
        if(!fault||!rejected||ready||published_state!==previous)$fatal(1,"fault did not freeze state");
        repeat(4)begin
            @(negedge clk);valid=1;op=1;
            @(posedge clk);#1;
            if(!fault||ready||done||req_valid||published_state!==previous)$fatal(1,"fault escaped");
        end
        @(negedge clk);reset=1;valid=0;corrupt_response=0;
        @(posedge clk);#1;
        if(fault||published_state!==INITIAL)$fatal(1,"fault reset failed");
        // Successful operation after reset, then corrupt a restore response
        // without changing its frame number.
        @(negedge clk);reset=0;valid=1;op=1;p1=0;p2=0;
        @(posedge clk);#1; cycles=1;
        while(!done)begin
            @(negedge clk);valid=0;@(posedge clk);#1;cycles=cycles+1;
            if(cycles>100)$fatal(1,"recovery timeout");
        end
        if(fault||rejected||published_state[31:0]!=1)$fatal(1,"recovery advance failed");
        @(negedge clk);valid=1;op=2;correction_frame=0;corrupt_response=2;previous=published_state;
        @(posedge clk);#1;cycles=1;
        while(!done)begin
            @(negedge clk);valid=0;@(posedge clk);#1;cycles=cycles+1;
            if(cycles>100)$fatal(1,"restore fault timeout");
        end
        if(!fault||!rejected||ready||published_state!==previous)$fatal(1,"same-frame restore fault escaped");
        @(negedge clk);reset=1;valid=0;corrupt_response=0;
        @(posedge clk);#1;
        @(negedge clk);reset=0;valid=1;op=1;
        @(posedge clk);#1;cycles=1;
        // Wait for an accepted request, then reset during the response wait.
        while(!rsp_ready)begin @(negedge clk);valid=0;@(posedge clk);#1;cycles=cycles+1;
            if(cycles>100)$fatal(1,"request acceptance timeout");
        end
        // Abort an in-flight operation and reset both endpoints.
        @(negedge clk);reset=1;valid=0;
        @(posedge clk);#1;
        if(fault||published_state!==INITIAL||done)$fatal(1,"interruption failed");
        @(negedge clk);reset=0;#1;
        if(!ready||req_valid||rsp_valid)$fatal(1,"interruption left stale transaction");
        $fclose(file);
        $display("PASS: wrong-frame and same-frame restore fault quarantine, reset recovery and in-flight reset");
        $finish;
    end
endmodule
