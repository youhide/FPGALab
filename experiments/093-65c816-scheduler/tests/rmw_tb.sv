module rmw_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,initial_native,initial_emu,final_state;
    logic [7:0] mem[0:131071];
    integer pass,cycle=0,at,writes=0;
    logic [23:0] last_high;
    logic high_expected;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<131072?mem[bus_addr]:8'hff;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)begin
        if(bus_addr!=24'h001204&&bus_addr!=24'h001205&&
           bus_addr!=24'h013000&&bus_addr!=24'h013001&&bus_addr!=24'h001200)
            $fatal(1,"unexpected write addr %h",bus_addr);
        if(bus_addr!=24'h001200)begin
            if(high_expected)begin
                if(!bus_addr[0])$fatal(1,"expected high byte first");
                last_high<=bus_addr;
            end else if(bus_addr+1!==last_high)$fatal(1,"RMW writeback address/order");
            high_expected<=!high_expected;
        end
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
    task automatic instruction;
        integer elapsed;
        begin
            if(!idle||fault)$fatal(1,"invalid start");
            step=1;bus_ready=0;@(negedge clk);step=0;elapsed=0;
            while(!done)begin
                bus_ready=((cycle+pass)%4)!=0;
                restore_valid=bus_valid&&bus_write;restore_state=~checkpoint;
                cycle=cycle+1;elapsed=elapsed+1;@(negedge clk);
                if(elapsed>80||restore_accepted)$fatal(1,"timeout or in-flight restore");
            end
            restore_valid=0;bus_ready=0;
            if(!idle||fault)$fatal(1,"unexpected fault");
        end
    endtask
    task automatic expect_state(input logic[15:0] a,input logic[7:0] p);
        if(checkpoint[15:0]!==a||checkpoint[119:112]!==p)
            $fatal(1,"A/P expected %h/%h got %h/%h",a,p,checkpoint[15:0],checkpoint[119:112]);
    endtask
    task automatic word_at(input integer addr,input logic[15:0] value);
        if({mem[addr+1],mem[addr]}!==value)$fatal(1,"memory %h expected %h actual %h",addr,value,{mem[addr+1],mem[addr]});
    endtask
    initial begin #1000000;$fatal(1,"watchdog");end
    initial begin
        mem['hfffc]=0;mem['hfffd]='h80;
        at='h8000;emit('h0a);emit('h6a);                // ASL A; ROR A
        emit('h06);emit(4);emit('h36);emit(3);           // ASL dp; ROL dp,X
        emit('h4e);emit(0);emit('h30);                   // LSR abs
        emit('h7e);emit('hff);emit('h2f);               // ROR abs,X
        emit('he6);emit(4);emit('hc6);emit(4);           // INC/DEC dp
        emit('h24);emit(4);emit('h04);emit(4);emit('h14);emit(4); // BIT/TSB/TRB dp
        emit('he4);emit(4);emit('hcc);emit(0);emit('h30); // CPX dp, CPY abs
        at='h9000;emit('h76);emit('hff);                // E ROR dp,X -> 1200
        initial_native={7'b0,1'b0,8'h00,8'h00,8'h01,16'h8000,16'h1200,16'h01ff,16'h0002,16'h0001,16'h8001};
        initial_emu={7'b0,1'b1,8'h31,8'h00,8'h01,16'h9000,16'h1200,16'h01ff,16'b0,16'h0001,16'hbeef};
        repeat(2)@(negedge clk);reset=0;bus_ready=1;repeat(2)@(negedge clk);bus_ready=0;
        for(pass=0;pass<2;pass=pass+1)begin
            mem['h1204]=1;mem['h1205]='h80;mem['h13000]=3;mem['h13001]=0;
            mem['h1200]=1;mem['h1201]='h55;high_expected=1;
            restore(initial_native);
            instruction();expect_state('h0002,1);instruction();expect_state('h8001,'h80);
            instruction();word_at('h1204,2);expect_state('h8001,1);
            instruction();word_at('h1204,5);expect_state('h8001,0);
            instruction();word_at('h13000,1);expect_state('h8001,1);
            instruction();word_at('h13000,'h8000);expect_state('h8001,'h81);
            instruction();word_at('h1204,6);expect_state('h8001,1);
            instruction();word_at('h1204,5);expect_state('h8001,1);
            instruction();expect_state('h8001,1);
            instruction();word_at('h1204,'h8005);expect_state('h8001,1);
            instruction();word_at('h1204,4);expect_state('h8001,1);
            instruction();expect_state('h8001,'h80);
            instruction();expect_state('h8001,'h80);
            if(!high_expected)$fatal(1,"incomplete wide RMW");
            if(pass==0)final_state=checkpoint;
            else if(final_state!==checkpoint)$fatal(1,"replay mismatch");
            restore(initial_emu);instruction();expect_state('hbeef,'hb1);
            word_at('h1200,'h5580);
        end
        if(writes!=34)$fatal(1,"write count %0d",writes);
        $display("PASS actual RMW byte order, 16-bit shifts/rotate/inc/dec/TSB/TRB, BIT/CPX/CPY, E-mode page wrap, 34 writes and in-flight restore fencing");
        $finish;
    end
endmodule
