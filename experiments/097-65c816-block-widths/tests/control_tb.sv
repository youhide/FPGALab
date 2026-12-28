module control_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,initial_native,final_native;
    logic [7:0] mem[0:131071];
    integer pass,cycle=0,at,writes=0,per_target;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<131072?mem[bus_addr]:8'hff;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)begin
        if(bus_addr>24'h000201||bus_addr<24'h0000ff)$fatal(1,"unexpected stack write %h",bus_addr);
        mem[bus_addr]<=bus_wdata;writes<=writes+1;
    end
    task automatic emit(input logic[7:0] v);
        begin mem[at]=v;at=at+1;end
    endtask
    task automatic restore(input logic[127:0] value);
        begin restore_state=value;restore_valid=1;@(negedge clk);restore_valid=0;
            if(!restore_accepted||checkpoint!==value||fault)$fatal(1,"restore failure");
        end
    endtask
    task automatic instruction(input logic nmi,input logic expect_fault);
        integer elapsed;
        begin
            if(!idle||fault)$fatal(1,"invalid instruction start");
            step=1;nmi_pending=nmi;bus_ready=0;@(negedge clk);step=0;nmi_pending=0;elapsed=0;
            if(interrupt_accepted!==(nmi?2'd2:2'd0))$fatal(1,"interrupt acceptance");
            while(!done)begin
                bus_ready=((cycle+pass)%4)!=0;
                cycle=cycle+1;elapsed=elapsed+1;@(negedge clk);
                if(elapsed>80)$fatal(1,"instruction timeout");
            end
            bus_ready=0;
            if(!idle||fault!==expect_fault)$fatal(1,"unexpected fault PC %h",checkpoint[95:80]);
        end
    endtask
    task automatic check_pc(input logic[7:0] bank,input logic[15:0] pc,sp);
        if(checkpoint[111:104]!==bank||checkpoint[95:80]!==pc||checkpoint[63:48]!==sp)
            $fatal(1,"PC/SP expected %h:%h/%h got %h:%h/%h",bank,pc,sp,checkpoint[111:104],checkpoint[95:80],checkpoint[63:48]);
    endtask
    initial begin #1000000;$fatal(1,"watchdog");end
    initial begin
        mem['hfffc]=0;mem['hfffd]='h80;
        mem['hfffa]=0;mem['hfffb]='ha0;
        at='h8000;
        emit('h0b);emit('h2b); // PHD PLD
        emit('h8b);emit('hab); // PHB PLB
        emit('h4b);emit('hab); // PHK PLB
        emit('hf4);emit('h34);emit('h12);emit('h2b); // PEA 1234 PLD
        emit('h62);emit(2);emit(0);per_target=at+2;emit('h2b); // PER +2 PLD
        emit('hf4);emit(0);emit('h12);emit('h2b); // PEA 1200 PLD
        emit('hd4);emit('hff);emit('h2b); // PEI ff; PLD
        emit('h82);per_target='h8100-(at+2);emit(8'(per_target));emit(8'(per_target>>8));
        at='h8100;emit('h6c);emit(0);emit('h30); // JMP (3000)
        at='h8120;emit('h7c);emit('h20);emit('h30); // JMP (3020,X)
        at='h8140;emit('hfc);emit('h40);emit('h30); // JSR (3040,X)
        emit('hdc);emit('h60);emit('h30);          // JML [3060]
        mem['h8160]='h60;
        mem['h3000]='h20;mem['h3001]='h81;
        mem['h3021]='h40;mem['h3022]='h81;
        mem['h3041]='h60;mem['h3042]='h81;
        mem['h3060]=0;mem['h3061]='h90;mem['h3062]=1;
        mem['h12ff]='h78;mem['h1300]='h56;
        mem['h9000]='h0b;mem['h9100]='h2b;mem['h9200]='h0b;mem['h9300]='hab;
        mem['ha000]='h40;
        initial_native={7'b0,1'b0,8'h04,8'h00,8'h02,16'h8000,16'h1200,16'h01ff,16'b0,16'h0001,16'b0};
        repeat(2)@(negedge clk);reset=0;bus_ready=1;repeat(2)@(negedge clk);bus_ready=0;
        for(pass=0;pass<2;pass=pass+1)begin
            restore(initial_native);
            instruction(0,0);check_pc(0,'h8001,'h01fd);
            if({mem['h1ff],mem['h1fe]}!==16'h1200)$fatal(1,"PHD stack");
            instruction(0,0);check_pc(0,'h8002,'h01ff);
            instruction(0,0);instruction(0,0);
            if(checkpoint[103:96]!==2)$fatal(1,"PLB");
            instruction(0,0);instruction(0,0);
            if(checkpoint[103:96]!==0)$fatal(1,"PHK / PLB");
            instruction(0,0);instruction(0,0);
            if(checkpoint[79:64]!==16'h1234)$fatal(1,"PEA / PLD");
            instruction(0,0);instruction(0,0);
            if(checkpoint[79:64]!==16'h800f)$fatal(1,"PER");
            instruction(0,0);instruction(0,0);instruction(0,0);instruction(0,0);
            if(checkpoint[79:64]!==16'h5678)$fatal(1,"PEI");
            instruction(0,0);check_pc(0,'h8100,'h01ff);
            instruction(0,0);check_pc(0,'h8120,'h01ff);
            instruction(0,0);check_pc(0,'h8140,'h01ff);
            instruction(0,0);check_pc(0,'h8160,'h01fd);
            if({mem['h1ff],mem['h1fe]}!==16'h8142)$fatal(1,"indexed JSR return");
            instruction(0,0);check_pc(0,'h8143,'h01ff);
            instruction(0,0);check_pc(1,'h9000,'h01ff);
            if(pass==0)final_native=checkpoint;
            else if(final_native!==checkpoint)$fatal(1,"native replay mismatch");
            // Emulation extended push decrements full intermediate S,
            // then restores the architectural page at retirement.
            restore({7'b0,1'b1,8'h30,8'h00,8'h00,16'h9000,16'h1234,16'h0100,16'b0,16'b0,16'b0});
            instruction(0,0);check_pc(0,'h9001,'h01fe);
            if(mem['h100]!==8'h12||mem['hff]!==8'h34)$fatal(1,"E PHD cross-page");
            mem['h200]='hcd;mem['h201]='hab;
            restore({7'b0,1'b1,8'h30,8'h00,8'h00,16'h9100,16'h1234,16'h01ff,16'b0,16'b0,16'b0});
            instruction(0,0);check_pc(0,'h9101,'h0101);
            if(checkpoint[79:64]!==16'habcd)$fatal(1,"E PLD cross-page");
            restore({7'b0,1'b1,8'h30,8'h00,8'h00,16'h9300,16'h1234,16'h01ff,16'b0,16'b0,16'b0});
            instruction(0,0);check_pc(0,'h9301,'h0100);
            if(checkpoint[103:96]!==8'hcd)$fatal(1,"E PLB extended page-two access");
            // A hardware interrupt following extended PHD must use
            // ordinary emulation stack wrapping, never the stale opcode's policy.
            restore({7'b0,1'b1,8'h30,8'h00,8'h00,16'h9200,16'h1234,16'h0102,16'b0,16'b0,16'b0});
            instruction(0,0);check_pc(0,'h9201,'h0100);
            instruction(1,0);check_pc(0,'ha000,'h01fd);
            if(mem['h100]!==8'h92||mem['h1ff]!==8'h01||mem['h1fe]!==8'h20)
                $fatal(1,"interrupt inherited extended stack mode");
            instruction(0,0);check_pc(0,'h9201,'h0100);
        end
        $display("PASS 13 stack/control encodings, native indirect jump/call/return, extended emulation stack and interrupt fencing; %0d actual stack writes",writes);
        $finish;
    end
endmodule
