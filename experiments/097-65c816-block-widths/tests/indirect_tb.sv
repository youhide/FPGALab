module indirect_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,initial_native,initial_emu,final_native,final_emu;
    logic [7:0] mem[0:131071];
    integer pass,writes=0,cycle=0,at;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<131072?mem[bus_addr]:8'hff;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)begin
        case(bus_addr)
            24'h013000,24'h013001,24'h013002,24'h013003,24'h010000,24'h010001,
            24'h000202,24'h000203,24'h00fffe,24'h00ffff,24'h0130fe,24'h014000,24'h014001:begin
                mem[bus_addr]<=bus_wdata;writes<=writes+1;
            end
            default:$fatal(1,"unexpected indirect write address %h",bus_addr);
        endcase
    end
    task automatic emit(input logic[7:0] op,arg);
        begin mem[at]=op;mem[at+1]=arg;at=at+2;end
    endtask
    task automatic restore(input logic[127:0] value);
        begin restore_state=value;restore_valid=1;
            @(negedge clk);restore_valid=0;
            if(!restore_accepted||checkpoint!==value||fault)$fatal(1,"restore failure");
        end
    endtask
    task automatic instruction(input logic expect_fault);
        integer elapsed;
        begin
            if(!idle||fault)$fatal(1,"invalid start");
            step=1;bus_ready=0;@(negedge clk);step=0;elapsed=0;
            while(!done)begin
                bus_ready=((cycle+pass)%4)!=0;cycle=cycle+1;elapsed=elapsed+1;
                @(negedge clk);
                if(elapsed>80)$fatal(1,"instruction timeout");
            end
            bus_ready=0;
            if(!idle||fault!==expect_fault)$fatal(1,"unexpected fault %b PC %h",fault,checkpoint[95:80]);
        end
    endtask
    task automatic accumulator(input logic[15:0] value);
        if(checkpoint[15:0]!==value)$fatal(1,"A expected %h got %h",value,checkpoint[15:0]);
    endtask
    initial begin #1000000;$fatal(1,"watchdog");end
    initial begin
        mem['hfffc]=0;mem['hfffd]='h80;at='h8000;
        emit('hb2,'h10); // LDA (dp)
        emit('h91,'h10); // STA (dp),Y
        emit('ha1,'h0f); // LDA (dp,X)
        emit('hb7,'h20); // LDA [dp],Y crosses bank
        emit('h97,'h20); // STA [dp],Y
        emit('ha7,'h20); // LDA [dp]
        emit('ha3,'h02); // LDA sr,S
        emit('h93,'h02); // STA (sr,S),Y
        emit('hb3,'h02); // LDA (sr,S),Y
        emit('h83,'h04); // STA sr,S
        emit('h92,'h10); // STA (dp)
        emit('h81,'h0f); // STA (dp,X)
        emit('h87,'h20); // STA [dp]
        emit('hb1,'h10); // LDA (dp),Y
        initial_native={7'b0,1'b0,8'h00,8'h00,8'h01,16'h8000,16'h1200,16'h01fe,16'h0002,16'h0001,16'b0};
        initial_emu={7'b0,1'b1,8'h30,8'h00,8'h01,16'h9000,16'h1200,16'h01ff,16'h0001,16'h0001,16'hbe00};
        at='h9000;emit('hb2,'hff);emit('ha1,'hfe);emit('ha7,'hff);emit('h92,'hff);emit('ha3,'h01);
        at='h9100;emit('h87,'h00); // bank-zero pointer crosses end
        at='h9200;emit('h81,'hfd); // unaligned E-mode (dp,X) page-end
        mem['h1210]=0;mem['h1211]='h30;
        mem['h1220]='hfe;mem['h1221]='hff;mem['h1222]=0;
        mem['h0200]=0;mem['h0201]='h30;
        mem['h12ff]='hfe;mem['h1200]='h30;mem['h1300]='h40;mem['h1301]=1;
        mem['h140fe]='h80;
        repeat(2)@(negedge clk);reset=0;bus_ready=1;
        repeat(2)@(negedge clk);bus_ready=0;
        for(pass=0;pass<2;pass=pass+1)begin
            mem['h13000]='h34;mem['h13001]='h12;mem['h13002]=0;mem['h13003]=0;
            mem['h10000]='hef;mem['h10001]='hbe;mem['hfffe]='hfe;mem['hffff]='hca;
            mem['h0202]=0;mem['h0203]=0;mem['h130fe]='h5a;mem['h130ff]='h99;
            restore(initial_native);
            instruction(0);accumulator('h1234);instruction(0);
            if({mem['h13003],mem['h13002]}!==16'h1234)$fatal(1,"short indexed store");
            instruction(0);accumulator('h1234);
            instruction(0);accumulator('hbeef);
            instruction(0);
            instruction(0);accumulator('hcafe);
            instruction(0);accumulator('h3000);
            instruction(0);instruction(0);accumulator('h3000);instruction(0);
            repeat(4)instruction(0);
            accumulator('h3000);
            if({mem['h13001],mem['h13000]}!==16'h3000||
               {mem['h13003],mem['h13002]}!==16'h3000||
               {mem['h0203],mem['h0202]}!==16'h3000||
               {mem['hffff],mem['hfffe]}!==16'h3000||
               {mem['h10001],mem['h10000]}!==16'hbeef)
                $fatal(1,"native indirect memory");
            if(pass==0)final_native=checkpoint;
            else if(checkpoint!==final_native)$fatal(1,"native replay mismatch");
            restore(initial_emu);
            instruction(0);accumulator('hbe5a);instruction(0);accumulator('hbe5a);
            instruction(0);accumulator('hbe80);instruction(0);
            if(mem['h130fe]!==8'h80||mem['h130ff]!==8'h99)$fatal(1,"emulation indirect store width");
            instruction(0);accumulator('hbe00);
            if(pass==0)final_emu=checkpoint;
            else if(checkpoint!==final_emu)$fatal(1,"emulation replay mismatch");
        end
        // A three-byte bank-zero pointer wraps from FFFF to 0000/0001.
        mem['hffff]=0;mem[0]='h40;mem[1]=1;
        restore({7'b0,1'b0,8'h00,8'h00,8'h01,16'h9100,16'hffff,16'h01ff,16'b0,16'b0,16'h1234});
        instruction(0);
        if({mem['h14001],mem['h14000]}!==16'h1234)$fatal(1,"bank-zero long pointer wrap");
        // The disputed unaligned emulation (dp,X) edge is still refused.
        restore({7'b0,1'b1,8'h30,8'h00,8'h01,16'h9200,16'h1201,16'h01ff,16'b0,16'h0001,16'h1234});
        instruction(1);
        if(writes!=32)$fatal(1,"unexpected writes %0d",writes);
        $display("PASS all 14 native indirect/stack-relative paths, emulation short-page and long-pointer rules; two replays, %0d actual writes, bank-end pointer wrap and one conservative trap",writes);
        $finish;
    end
endmodule
