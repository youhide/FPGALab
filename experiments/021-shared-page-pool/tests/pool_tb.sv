`timescale 1ns/1ps
module pool_tb;
    localparam WORDS=4096,DEPTH=5120,ADDR_BITS=$clog2(DEPTH);
    reg clk=0,reset=1,valid=0,inject_error=0;
    reg[2:0] op=0;
    reg[11:0] write_address=0;
    reg[31:0] write_data=0,target_frame=0,error_index=0;
    wire ready,done,rejected,pool_full,fault,frame_open,req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    wire[31:0] published_frame,retained_floor,wdata,rdata;
    wire[5:0] allocated_pages;
    wire[ADDR_BITS-1:0] addr;
    pooled_undo dut(clk,reset,valid,op,write_address,write_data,target_frame,ready,done,rejected,pool_full,fault,frame_open,
        published_frame,retained_floor,allocated_pages,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
    memory_model #(.WORDS(DEPTH),.BANKS(1)) mem(clk,reset,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready,inject_error,error_index);
    always #5 clk=~clk;
    reg[31:0] oracle[0:WORDS-1],saved[0:WORDS-1],at_one[0:WORDS-1];
    reg[31:0] history[0:3][0:WORDS-1];
    reg[31:0] rng=32'hba119c35,round_start,rewind_target;
    integer group,f,w;
    integer i,j,commands=0,failures=0,full_rejections=0,checks=0,log_writes=0,peak=0,max_ticks=0;
    always @(posedge clk)if(!reset&&req_valid&&req_ready&&req_write&&addr>=WORDS)log_writes=log_writes+1;
    task automatic send(input[2:0] operation,input[11:0] address,input[31:0] data,target,input bit fail,want_full,want_fault);
        integer ticks;
        begin
            @(negedge clk);if(!ready)$fatal(1,"not ready");
            valid=1;op=operation;write_address=address;write_data=data;target_frame=target;
            @(posedge clk);#1;ticks=1;
            while(!done)begin
                @(negedge clk);valid=0;@(posedge clk);#1;ticks=ticks+1;
                if(ticks>200000)$fatal(1,"command timeout %d",operation);
            end
            if(rejected!==fail||pool_full!==want_full||fault!==want_fault)
                $fatal(1,"unexpected result op=%d address=%d rejected=%b pool_full=%b fault=%b",operation,address,rejected,pool_full,fault);
            commands=commands+1;if(fail)failures=failures+1;if(want_full)full_rejections=full_rejections+1;
            if(ticks>max_ticks)max_ticks=ticks;if(allocated_pages>peak)peak=allocated_pages;
            if(operation==1&&!fail)oracle[address]=data;
            @(negedge clk);valid=0;
        end
    endtask
    task automatic begin_frame;
        begin send(0,0,0,0,0,0,0);if(!frame_open)$fatal(1,"frame not open");end
    endtask
    task automatic write_word(input[11:0] address,input[31:0] data);
        begin send(1,address,data,0,0,0,0);end
    endtask
    task automatic end_frame;
        begin send(2,0,0,0,0,0,0);if(frame_open)$fatal(1,"frame open after end");end
    endtask
    task automatic verify_state;
        integer k,count;
        begin
            count=0;
            for(k=0;k<32;k=k+1)if(dut.used[k])count=count+1;
            if(count!=allocated_pages)$fatal(1,"pool accounting wrong");
            for(k=0;k<WORDS;k=k+1)begin
                if(mem.ram[k]!==oracle[k])$fatal(1,"RAM diverged word %0d actual %h expected %h",k,mem.ram[k],oracle[k]);
                checks=checks+1;
            end
        end
    endtask
    initial begin
        @(posedge clk);#1;
        for(i=0;i<WORDS;i=i+1)begin oracle[i]=32'(i)*32'h9e3779b9;mem.ram[i]=oracle[i];end
        repeat(3)@(negedge clk);reset=0;
        begin_frame();write_word(0,32'h12345678);write_word(1,32'h87654321);write_word(160,32'h55);end_frame();
        if(allocated_pages!=2||published_frame!=1)$fatal(1,"first-write allocation");
        verify_state();for(i=0;i<WORDS;i=i+1)at_one[i]=oracle[i];
        begin_frame();write_word(0,1);write_word(224,2);end_frame();
        begin_frame();write_word(160,3);write_word(32,4);write_word(64,5);end_frame();
        if(allocated_pages!=7)$fatal(1,"pool accounting across frames");
        verify_state();send(3,0,0,1,0,0,0);
        for(i=0;i<WORDS;i=i+1)oracle[i]=at_one[i];
        verify_state();if(allocated_pages!=2||published_frame!=1)$fatal(1,"rewind release");
        begin_frame();write_word(96,32'hfeedface);end_frame();
        send(5,0,0,2,0,0,0);verify_state();
        if(allocated_pages!=0||retained_floor!=2)$fatal(1,"release floor");
        send(3,0,0,0,1,0,0);
        // Exhaust a single open frame, with zero modification to an unseen page.
        for(i=0;i<WORDS;i=i+1)saved[i]=oracle[i];
        begin_frame();
        for(i=0;i<32;i=i+1)write_word(12'(i*32),32'hd0000000+32'(i));
        if(allocated_pages!=32)$fatal(1,"pool not full");
        send(1,12'd1024,32'hdeadbeef,0,1,1,0);verify_state();
        write_word(0,32'habcdef01); // repeat on already saved page remains possible
        send(4,0,0,0,0,0,0);
        for(i=0;i<WORDS;i=i+1)oracle[i]=saved[i];
        verify_state();if(frame_open||allocated_pages!=0||published_frame!=2)$fatal(1,"abort did not free history");
        // Capacity pressure across retained frames; abort only newest then release confirmed ones.
        for(j=0;j<3;j=j+1)begin
            begin_frame();for(i=0;i<10;i=i+1)write_word(12'((j*10+i)*32),32'hc0000000+32'(j*10+i));end_frame();
        end
        if(allocated_pages!=30||published_frame!=5)$fatal(1,"cross-frame accounting");
        verify_state();for(i=0;i<WORDS;i=i+1)saved[i]=oracle[i];
        begin_frame();write_word(0,32'hf001);write_word(32,32'hf002);
        send(1,12'd64,32'hf003,0,1,1,0);
        send(4,0,0,0,0,0,0);
        for(i=0;i<WORDS;i=i+1)oracle[i]=saved[i];
        verify_state();if(allocated_pages!=30)$fatal(1,"abort freed retained frames");
        send(5,0,0,4,0,0,0);
        if(allocated_pages!=10||retained_floor!=4)$fatal(1,"selective retirement");
        begin_frame();write_word(0,32'habcd);end_frame();verify_state();
        send(5,0,0,6,0,0,0);
        if(allocated_pages!=0)$fatal(1,"release leaked");
        // Even empty frames are bounded by explicit confirmation.
        repeat(4)begin begin_frame();end_frame();end
        send(0,0,0,0,1,0,0);send(5,0,0,8,0,0,0);begin_frame();
        send(4,0,0,0,0,0,0);verify_state();
        // A history-copy fault must quarantine before any live write to that page.
        begin_frame();inject_error=1;error_index=WORDS;
        send(1,12'd2048,32'hdec0de,0,1,0,1);
        if(mem.ram[2048]!==oracle[2048]||ready)$fatal(1,"failed copy modified live memory or did not quarantine");
        @(negedge clk);reset=1;inject_error=0;repeat(2)@(negedge clk);reset=0;
        if(allocated_pages!=0||published_frame!=0||fault)$fatal(1,"reset recovery");
        // Deterministic mixed replay/release soak, full live memory compared after every frame.
        for(group=0;group<24;group=group+1)begin
            round_start=published_frame;
            for(f=0;f<4;f=f+1)begin
                for(i=0;i<WORDS;i=i+1)history[f][i]=oracle[i];
                begin_frame();
                for(w=0;w<4;w=w+1)begin
                    rng=rng^(rng<<13);rng=rng^(rng>>17);rng=rng^(rng<<5);
                    write_word(rng[11:0],rng);
                end
                end_frame();verify_state();
            end
            rewind_target=round_start+32'(group%4);
            send(3,0,0,rewind_target,0,0,0);
            for(i=0;i<WORDS;i=i+1)oracle[i]=history[group%4][i];
            verify_state();
            while(published_frame!=round_start+4)begin
                begin_frame();
                for(w=0;w<4;w=w+1)begin
                    rng=rng^(rng<<13);rng=rng^(rng>>17);rng=rng^(rng<<5);
                    write_word(rng[11:0],rng);
                end
                end_frame();verify_state();
            end
            send(5,0,0,round_start+4,0,0,0);
            if(allocated_pages!=0)$fatal(1,"randomized retirement leaked");
            verify_state();
        end
        // A live-memory fault during rewind must not publish an earlier frame.
        round_start=published_frame;
        begin_frame();write_word(12'd2048,32'h1234beef);end_frame();
        inject_error=1;error_index=2048;
        send(3,0,0,round_start,1,0,1);
        if(published_frame!=round_start+1||ready)$fatal(1,"failed rewind published");
        $display("PASS: %0d commands, %0d rejections including %0d capacity refusals, %0d exact RAM words",commands,failures,full_rejections,checks);
        $display("POOL: peak %0d pages, %0d history writes, max command %0d simulated clock edges; selective release, abort and fault quarantine verified",peak,log_writes,max_ticks);
        $finish;
    end
    initial begin #200000000;$fatal(1,"timeout");end
endmodule
