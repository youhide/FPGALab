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
    integer irq_gold=0,nmi_gold=0,irq_pred=0,nmi_pred=0,writes_gold=0,writes_pred=0,divergent=0;
    integer reference_irq=0,reference_nmi=0;
    logic [15:0] sum,prior_a,target0,target1,event_sum,pointer;
    logic [31:0] initial_ptr,initial_t0,initial_t1,initial_rmw;
    logic [15:0] rmw_count;
    
    logic [31:0] stack126,stack127,initial_word,initial126,initial127;
    logic [1:0] pending;
    logic [159:0] final_snapshot;
    logic [1:0] in1[4],in2[4];
    always @(posedge clk)if(!system_reset)begin
        if(peer[0].dut.core_write_valid&&peer[0].dut.core_write_ready)writes_gold<=writes_gold+1;
        if(peer[1].dut.core_write_valid&&peer[1].dut.core_write_ready)writes_pred<=writes_pred+1;
        if(peer[0].dut.core.interrupt_accepted==1)irq_gold<=irq_gold+1;
        if(peer[0].dut.core.interrupt_accepted==2)nmi_gold<=nmi_gold+1;
        if(peer[1].dut.core.interrupt_accepted==1)irq_pred<=irq_pred+1;
        if(peer[1].dut.core.interrupt_accepted==2)nmi_pred<=nmi_pred+1;
    end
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
                if(elapsed>50000)$fatal(1,"command timeout");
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
    task automatic verify_boundary(input integer which,input integer frame_no,
        input logic[15:0] expected_sum,input logic[1:0] expected_pending);
        begin
            if(published_regs[which][159:158]!==expected_pending||
               published_regs[which][157:153]!==0||
               published_regs[which][152]!==0||
               published_regs[which][151:144]!==8'h04||
               published_regs[which][143:136]!==0||
               published_regs[which][127:112]!==16'h8000||
               published_regs[which][111:96]!==16'h2000||
               published_regs[which][95:80]!==16'h01ff||
               published_regs[which][63:48]!==16'(frame_no)||
               published_regs[which][47:32]!==expected_sum||
               published_regs[which][31:0]!==32'(frame_no))
                $fatal(1,"boundary wrong peer %0d frame=%0d sum=%h pending=%b checkpoint=%h",
                    which,frame_no,expected_sum,expected_pending,published_regs[which]);
        end
    endtask
    initial begin #100000000;$fatal(1,"simulation watchdog");end
    initial begin
        for(i=0;i<2;i=i+1)begin op[i]=0;p1[i]=0;p2[i]=0;correction_frame[i]=0;correction_input[i]=0;end
        repeat(2)@(negedge clk);system_reset=0;
        wait(host_ready==2'b11);@(negedge clk);
        initial_word=peer[0].dut.mem.ram[2048];
        initial126=peer[0].dut.mem.ram[126];initial127=peer[0].dut.mem.ram[127];
        initial_ptr=peer[0].dut.mem.ram[2049];initial_t0=peer[0].dut.mem.ram[2050];initial_t1=peer[0].dut.mem.ram[2051];initial_rmw=peer[0].dut.mem.ram[2052];rmw_count=initial_rmw[15:0];
        stack126=initial126;stack127=initial127;event_sum=initial_word[15:0];pending=0;prior_a=0;
        target0=initial_t0[15:0];target1=initial_t1[15:0];pointer=0;sum=0;
        for(i=0;i<32;i=i+1)begin
            confirmed_next=i*4;
            for(j=0;j<4;j=j+1)begin
                f=i*4+j;in1[j]=2'((f*17+3)%4);in2[j]={j[0],j[1]};
                // Independent frame-level oracle: previous frame schedules
                // the events; NMI is serviced before CLI, IRQ after CLI.
                if(pending[1])begin
                    event_sum=event_sum+16'd32;reference_nmi=reference_nmi+1;
                    stack126={prior_a,initial126[15:0]};stack127=32'h00800004;
                end
                if(pending[0])begin
                    event_sum=event_sum+16'd16;reference_irq=reference_irq+1;
                    stack126={prior_a,initial126[15:0]};stack127=32'h00800100;
                end
                if(in2[j][0])begin
                    pointer=16'h200c;target1=target1+16'({in2[j],in1[j]});sum=target1;
                end else begin
                    pointer=16'h2008;target0=target0+16'({in2[j],in1[j]});sum=target0;
                end
                prior_a=sum;pending=in2[j];rmw_count=rmw_count+1;
                command(0,1,in1[j],in2[j],0,0,0);
                verify_boundary(0,f+1,sum,pending);
                if(peer[0].dut.mem.ram[2048]!=={initial_word[31:16],event_sum}||
                    peer[0].dut.mem.ram[2049]!=={initial_ptr[31:16],pointer}||
                    peer[0].dut.mem.ram[2050]!=={initial_t0[31:16],target0}||
                    peer[0].dut.mem.ram[2051]!=={initial_t1[31:16],target1}||
                    peer[0].dut.mem.ram[2052]!=={initial_rmw[31:16],rmw_count}||
                    peer[0].dut.mem.ram[126]!==stack126||peer[0].dut.mem.ram[127]!==stack127)
                    $fatal(1,"independent RAM/interrupt stack oracle frame=%0d expected stack=%h/%h actual=%h/%h",
                        f,stack126,stack127,peer[0].dut.mem.ram[126],peer[0].dut.mem.ram[127]);
                command(1,1,in1[j],0,0,0,0);
            end
            if(published_regs[0][159:158]===published_regs[1][159:158]||
               peer[0].dut.mem.ram[2051]===peer[1].dut.mem.ram[2051]||
               peer[0].dut.mem.ram[2049]===peer[1].dut.mem.ram[2049])
                $fatal(1,"fixture lacks a genuine pending-event and RAM divergence");
            divergent=divergent+1;
            command(1,1,0,0,0,0,1);
            for(j=0;j<4;j=j+1)begin
                command(1,2,0,0,i*4+j,in2[j],0);
                corrections=corrections+1;replays=replays+4-j;
            end
            if(published_regs[0]!==published_regs[1]||memory_frame[0]!==memory_frame[1])$fatal(1,"checkpoint divergent");
            verify_boundary(1,(i+1)*4,sum,pending);
            for(k=0;k<4096;k=k+1)begin
                if(peer[0].dut.mem.ram[k]!==peer[1].dut.mem.ram[k])$fatal(1,"RAM difference %0d",k);
                if((k<2048||k>2052)&&k!=126&&k!=127&&peer[0].dut.mem.ram[k]!==32'(32'h9e3779b9*32'(k)))$fatal(1,"untouched word changed %0d",k);
                comparisons=comparisons+1;
            end
            if(i>0)command(1,2,0,0,i*4-1,0,1);
        end
        confirmed_next=129;command(1,1,0,0,0,0,1);
        confirmed_next=0;command(1,1,0,0,0,0,1);
        confirmed_next=128;command(1,2,0,0,127,3,1);
        if(refusals!=66||published_regs[0]!==published_regs[1])$fatal(1,"refusal mismatch");
        if(irq_gold!=reference_irq||nmi_gold!=reference_nmi||
            writes_gold!=6*128+8*(irq_gold+nmi_gold)||
            writes_pred!=6*(128+replays)+8*(irq_pred+nmi_pred)||
            divergent!=32||peak>8)$fatal(1,"workload mismatch");
        $display("PASS %0d divergent pointer-target/event/RAM groups repaired; %0d golden IRQ, %0d NMI; %0d speculative/replay IRQ, %0d NMI",divergent,irq_gold,nmi_gold,irq_pred,nmi_pred);
        $display("PASS 128 forward frames per peer; %0d corrections; %0d historical frames; %0d RAM words; %0d publications; %0d/%0d journal writes; peak %0d pooled pages; %0d refusals",corrections,replays,comparisons,commits,writes_gold,writes_pred,peak,refusals);
        final_snapshot=published_regs[0];
        // Both published peers are waiting on the NMI scheduled by frame 127.
        // A load failure or a partial interrupt stack mutation must not clear
        // that published pending event or expose a new state.
        confirmed_next=128;op[0]=1;p1[0]=1;p2[0]=0;valid[0]=1;@(negedge clk);valid[0]=0;
        wait(peer[0].dut.load_rsp_valid);force peer[0].dut.load_error=1;
        @(posedge clk);@(negedge clk);release peer[0].dut.load_error;
        wait(fault[0]);@(negedge clk);
        if(host_ready[0]||publish[0]||published_regs[0]!==final_snapshot||
           peer[0].dut.mem.ram[2048]!=={initial_word[31:16],event_sum})
            $fatal(1,"interrupt read fault escaped");
        op[1]=1;p1[1]=1;p2[1]=0;valid[1]=1;@(negedge clk);valid[1]=0;
        // The third acknowledged interrupt push is PCL=0 at main entry,
        // replacing the prior IRQ's saved PCL=1.
        repeat(3)@(posedge peer[1].dut.core_write_done);
        force peer[1].dut.core_write_error=1;
        @(posedge clk);@(negedge clk);release peer[1].dut.core_write_error;
        wait(fault[1]);@(negedge clk);
        if(host_ready[1]||publish[1]||published_regs[1]!==final_snapshot||
           peer[1].dut.mem.ram[127][15:8]!==0||
           peer[1].dut.mem.ram[2048]!=={initial_word[31:16],event_sum})
            $fatal(1,"partial interrupt stack write escaped");
        system_reset=1;repeat(2)@(negedge clk);system_reset=0;confirmed_next=0;
        wait(host_ready==2'b11);@(negedge clk);
        if(fault||published_regs[0][159:158]!==0||published_regs[1][159:158]!==0||
            published_regs[0][31:0]!==0||published_regs[1][31:0]!==0||
            peer[0].dut.mem.ram[126]!==initial126||peer[1].dut.mem.ram[126]!==initial126||
            peer[0].dut.mem.ram[127]!==initial127||peer[1].dut.mem.ram[127]!==initial127||
            peer[0].dut.mem.ram[2048]!==initial_word||peer[1].dut.mem.ram[2048]!==initial_word||
           peer[0].dut.mem.ram[2049]!==initial_ptr||peer[1].dut.mem.ram[2049]!==initial_ptr||
           peer[0].dut.mem.ram[2050]!==initial_t0||peer[1].dut.mem.ram[2050]!==initial_t0||
           peer[0].dut.mem.ram[2051]!==initial_t1||peer[1].dut.mem.ram[2051]!==initial_t1||peer[0].dut.mem.ram[2052]!==initial_rmw||peer[1].dut.mem.ram[2052]!==initial_rmw)
            $fatal(1,"reset failed");
        $display("PASS both interrupt read and partial stack-write faults preserve published pending events; reset restores CPU, event state and RAM");
        // A corrupted reserved bit in the composite restore checkpoint
        // must fail before loading any CPU/pending-event state.
        command(0,1,1,3,0,0,0);
        final_snapshot=published_regs[0];
        wait(host_ready[0]);@(negedge clk);
        op[0]=2;p1[0]=0;p2[0]=0;correction_frame[0]=0;correction_input[0]=2;
        valid[0]=1;@(negedge clk);valid[0]=0;
        wait(peer[0].dut.core_req_valid&&peer[0].dut.core_restore&&peer[0].dut.core_req_ready);
        force peer[0].dut.core_restore_regs[157]=1;
        @(posedge clk);@(negedge clk);release peer[0].dut.core_restore_regs[157];
        wait(fault[0]);@(negedge clk);
        if(host_ready[0]||publish[0]||published_regs[0]!==final_snapshot)
            $fatal(1,"corrupt composite checkpoint escaped");
        $display("PASS corrupted reserved checkpoint bit refused without publishing");
        // Inject a bad pointer value during STA (dp), after its valid
        // memory ADC. The read is outside the journaled write set but inside RAM.
        // The first write must fault before any unauthorized word changes.
        system_reset=1;repeat(2)@(negedge clk);system_reset=0;confirmed_next=0;
        wait(host_ready==2'b11);@(negedge clk);
        final_snapshot=published_regs[0];
        op[0]=1;p1[0]=1;p2[0]=1;valid[0]=1;@(negedge clk);valid[0]=0;
        wait(peer[0].dut.core.cpu.opcode==8'h92&&peer[0].dut.core.bus_valid&&
             !peer[0].dut.core.bus_write&&peer[0].dut.core.bus_addr==24'h002004);
        force peer[0].dut.core.load_data=32'h00002200;
        wait(peer[0].dut.core.bus_valid&&peer[0].dut.core.bus_write&&
             peer[0].dut.core.bus_addr==24'h002200);
        release peer[0].dut.core.load_data;
        wait(fault[0]);@(negedge clk);
        if(host_ready[0]||publish[0]||published_regs[0]!==final_snapshot||
           peer[0].dut.mem.ram[2176]!==32'(32'h9e3779b9*32'd2176))
            $fatal(1,"unauthorized indirect write escaped");
        $display("PASS corrupt indirect store target rejected before unauthorized RAM write; publication quarantined");
        $finish;
    end
endmodule
