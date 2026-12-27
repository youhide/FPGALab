module tb;
    logic clk=0,system_reset=1;
    logic [1:0] valid=0,op[2],p1[2],p2[2],correction_input[2];
    logic [31:0] correction_frame[2],confirmed_next=0;
    logic [1:0] correction_player='1;
    wire [1:0] boot_ready,host_ready,done,rejected,fault,publish;
    wire [159:0] published_regs[2];
    wire [31:0] memory_frame[2],retained_floor[2];
    wire [3:0] allocated_pages[2];
    genvar g;
    generate for(g=0;g<2;g=g+1)begin:peer
        console816 dut(clk,system_reset,valid[g],op[g],p1[g],p2[g],correction_frame[g],confirmed_next,
            correction_player[g],correction_input[g],boot_ready[g],host_ready[g],done[g],rejected[g],fault[g],publish[g],
            published_regs[g],memory_frame[g],retained_floor[g],allocated_pages[g]);
    end endgenerate
    always #5 clk=~clk;
    integer i,j,k,f,elapsed,corrections=0,comparisons=0,replays=0,commits=0,peak=0,refusals=0;
    logic [15:0] sum,previous_sum;
    logic [159:0] final_snapshot;
    integer writes_gold=0,writes_pred=0,divergent_groups=0;
    always @(posedge clk)if(!system_reset)begin
        if(peer[0].dut.core_write_valid&&peer[0].dut.core_write_ready)writes_gold<=writes_gold+1;
        if(peer[1].dut.core_write_valid&&peer[1].dut.core_write_ready)writes_pred<=writes_pred+1;
    end
    logic [31:0] initial_word,initial_stack_word;
    logic [1:0] in1[4],in2[4];
    task automatic command(input integer which,input logic[1:0] kind,
        input logic[1:0] a,b,input integer target,input logic[1:0] correction,input logic expect_reject);
        logic [159:0] before_state;
        begin
            elapsed=0;
            while(!host_ready[which])begin @(negedge clk);elapsed=elapsed+1;if(elapsed>50000)$fatal(1,"ready timeout");end
            before_state=published_regs[which];
            op[which]=kind;p1[which]=a;p2[which]=b;correction_frame[which]=target;correction_input[which]=correction;
            valid[which]=1;@(negedge clk);valid[which]=0;
            while(!done[which])begin
                if(publish[which]||published_regs[which]!==before_state)$fatal(1,"speculative state escaped");
                if(fault[which])$fatal(1,"fault peer=%0d op=%0d frame=%0d target=%0d",which,kind,memory_frame[which],target);
                @(negedge clk);elapsed=elapsed+1;
                if(elapsed>50000)$fatal(1,"command timeout peer=%0d op=%0d mem_frame=%0d control phase=%0d core phase=%0d memphase=%0d cpu checkpoint=%h",which,kind,memory_frame[which],
                    peer[0].dut.ctrl.phase,peer[0].dut.core.phase,peer[0].dut.core.memphase,peer[0].dut.core.checkpoint);
            end
            if(fault[which]||rejected[which]!==expect_reject)$fatal(1,"unexpected result");
            if(expect_reject)begin
                refusals=refusals+1;
                if(publish[which]||published_regs[which]!==before_state)$fatal(1,"rejected command published");
            end else begin
                if(!publish[which]||memory_frame[which]!==published_regs[which][31:0])$fatal(1,"commit mismatch");
                commits=commits+1;
            end
            if(allocated_pages[which]>peak)peak=allocated_pages[which];
        end
    endtask
    initial begin
        #100000000; $fatal(1,"simulation watchdog");
    end
    initial begin
        for(i=0;i<2;i=i+1)begin op[i]=0;p1[i]=0;p2[i]=0;correction_frame[i]=0;correction_input[i]=0;end
        repeat(2)@(negedge clk);system_reset=0;
        wait(host_ready==2'b11);@(negedge clk);
        initial_word=peer[0].dut.mem.ram[2048];initial_stack_word=peer[0].dut.mem.ram[125];sum=initial_word[15:0];
        for(i=0;i<32;i=i+1)begin
            confirmed_next=i*4;
            for(j=0;j<4;j=j+1)begin
                f=i*4+j;
                in1[j]=2'((f*17+3)%4);in2[j]=2'((f*13+1)%4);
                previous_sum=(f==0)?16'b0:sum;
                sum=sum-16'({in2[j],in1[j]});
                command(0,1,in1[j],in2[j],0,0,0);
                command(1,1,in1[j],0,0,0,0);
            end
            if(peer[0].dut.mem.ram[125]===peer[1].dut.mem.ram[125]||
                peer[0].dut.mem.ram[2048]===peer[1].dut.mem.ram[2048])
                $fatal(1,"fixture failed to create a genuine input-dependent stack/RAM difference");
            divergent_groups=divergent_groups+1;
            // Refuse the fifth speculative frame without any RAM mutation.
            command(1,1,0,0,0,0,1);
            // Correct every predicted remote input, oldest first.
            for(j=0;j<4;j=j+1)begin
                command(1,2,0,0,i*4+j,in2[j],0);
                corrections=corrections+1;replays=replays+4-j;
            end
            if(published_regs[0]!==published_regs[1]||memory_frame[0]!==memory_frame[1]||
                published_regs[0][47:32]!==sum||published_regs[0][63:48]!==16'((i+1)*4)||
                published_regs[0][95:80]!==16'h01ff||
                published_regs[0][127:112]!==16'h8000)
                $fatal(1,"CPU divergent group %0d expected sum %h gold %h predicted %h",i,sum,published_regs[0],published_regs[1]);
            if(peer[0].dut.mem.ram[2048]!=={initial_word[31:16],sum})
                $fatal(1,"byte RMW corrupted neighbour or sum");
            if(peer[0].dut.mem.ram[125]!=={8'h05,sum,initial_stack_word[7:0]}||
               peer[0].dut.mem.ram[126]!=={previous_sum,16'h0081}||
               peer[0].dut.mem.ram[127]!=={16'h8002,16'((i+1)*4-1)})
                $fatal(1,"input-dependent stack RAM wrong: %h %h %h sum=%h",
                    peer[0].dut.mem.ram[125],peer[0].dut.mem.ram[126],peer[0].dut.mem.ram[127],sum);
            for(k=0;k<4096;k=k+1)begin
                if(peer[0].dut.mem.ram[k]!==peer[1].dut.mem.ram[k])$fatal(1,"RAM difference %0d",k);
                if(k!=2048&&(k<125||k>127)&&peer[0].dut.mem.ram[k]!==32'(32'h9e3779b9*32'(k)))$fatal(1,"untouched word changed %0d",k);
                comparisons=comparisons+1;
            end
            if(i>0)command(1,2,0,0,i*4-1,0,1);
        end
        confirmed_next=129;command(1,1,0,0,0,0,1);
        confirmed_next=0;command(1,1,0,0,0,0,1);
        confirmed_next=128;command(1,2,0,0,127,3,1);
        if(refusals!=66)$fatal(1,"wrong refusal count %0d",refusals);
        if(published_regs[0]!==published_regs[1])$fatal(1,"reject diverged");
        $display("PASS %0d full-window/stale/invalid-floor commands refused",refusals);
        if(writes_gold!=1664||writes_pred!=5824||divergent_groups!=32||peak!=8)
            $fatal(1,"unexpected workload counts %d %d %d %d",writes_gold,writes_pred,divergent_groups,peak);
        $display("PASS %0d genuinely divergent stack/RAM groups repaired; %0d golden and %0d predicted/replay journal writes",
            divergent_groups,writes_gold,writes_pred);
        $display("PASS 128 forward frames per peer; %0d late corrections; %0d historical frames replayed; %0d exact RAM-word comparisons; %0d publications; peak %0d pooled pages per console",corrections,replays,comparisons,commits,peak);
        final_snapshot=published_regs[0];
        // The read response is deliberately corrupt. No candidate state
        // can be published, and the terminal owner stops accepting commands.
        confirmed_next=128;
        op[0]=1;p1[0]=1;p2[0]=0;valid[0]=1;@(negedge clk);valid[0]=0;
        wait(peer[0].dut.load_rsp_valid);force peer[0].dut.load_error=1;
        @(posedge clk);@(negedge clk);release peer[0].dut.load_error;
        wait(fault[0]);@(negedge clk);
        if(host_ready[0]||publish[0]||published_regs[0]!==final_snapshot||
           peer[0].dut.mem.ram[2048]!=={initial_word[31:16],sum})
            $fatal(1,"read fault escaped");
        // A store may already have physically changed one byte before
        // its response is rejected. The previous publication must remain,
        // and the partial live RAM is quarantined until reset.
        op[1]=1;p1[1]=1;p2[1]=0;valid[1]=1;@(negedge clk);valid[1]=0;
        // The eleventh acknowledged write is the low byte of the
        // input-dependent saved accumulator, before its later live word store.
        repeat(11)@(posedge peer[1].dut.core_write_done);
        force peer[1].dut.core_write_error=1;
        @(posedge clk);@(negedge clk);release peer[1].dut.core_write_error;
        wait(fault[1]);@(negedge clk);
        if(host_ready[1]||publish[1]||published_regs[1]!==final_snapshot||
           peer[1].dut.mem.ram[125][15:8]!==8'(sum-1)||
           peer[1].dut.mem.ram[2048]!=={initial_word[31:16],sum})
            $fatal(1,"partial write not quarantined");
        repeat(20)@(negedge clk);
        if(host_ready!=0||published_regs[0]!==final_snapshot||published_regs[1]!==final_snapshot)
            $fatal(1,"terminal fault recovered without reset");
        system_reset=1;repeat(2)@(negedge clk);system_reset=0;confirmed_next=0;
        wait(host_ready==2'b11);@(negedge clk);
        if(fault||published_regs[0][31:0]!==0||published_regs[1][31:0]!==0||
            peer[0].dut.mem.ram[125]!==initial_stack_word||peer[1].dut.mem.ram[125]!==initial_stack_word||
            peer[0].dut.mem.ram[2048]!==initial_word||peer[1].dut.mem.ram[2048]!==initial_word)
            $fatal(1,"reset failed");
        $display("PASS injected load and partial stack-write response faults remain unpublished; reset reinitializes both consoles");
        $finish;
    end
endmodule
