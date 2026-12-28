module address_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,initial_native,initial_emu,final_native,final_emu;
    logic [7:0] mem[0:196607];
    integer pass,writes=0,cycle=0,i,at;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<196608?mem[bus_addr]:8'hff;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)begin
        if(bus_addr!=24'h001400&&bus_addr!=24'h001401&&
           bus_addr!=24'h020000&&bus_addr!=24'h020001&&bus_addr!=24'h001200)
            $fatal(1,"unexpected write address %h",bus_addr);
        mem[bus_addr]<=bus_wdata;writes<=writes+1;
    end
    task automatic emit(input logic[7:0] v);
        begin mem[at]=v;at=at+1;end
    endtask
    task automatic restore(input logic[127:0] value);
        begin restore_state=value;restore_valid=1;
            @(negedge clk);restore_valid=0;
            if(!restore_accepted||checkpoint!==value||fault)$fatal(1,"restore failure");
        end
    endtask
    task automatic instruction;
        integer elapsed;
        begin
            if(!idle||fault)$fatal(1,"invalid instruction start");
            step=1;bus_ready=0;@(negedge clk);step=0;elapsed=0;
            while(!done)begin
                bus_ready=((cycle+pass)%4)!=0;
                cycle=cycle+1;elapsed=elapsed+1;@(negedge clk);
                if(elapsed>80)$fatal(1,"instruction timeout");
            end
            bus_ready=0;
            if(!idle||fault)$fatal(1,"instruction trap");
        end
    endtask
    initial begin #1000000;$fatal(1,"watchdog");end
    initial begin
        mem['hfffc]=0;mem['hfffd]=8'h80;at='h8000;
        emit('ha9);emit('h00);emit('h12); // LDA #1200
        emit('h5b);                       // TCD
        emit('ha2);emit('h01);emit('h01); // LDX #0101
        emit('ha9);emit('hef);emit('hbe); // LDA #beef
        emit('h95);emit('hff);            // STA dp,X -> 001400
        emit('hb5);emit('hff);            // LDA dp,X
        emit('haa);emit('h8a);            // TAX / TXA
        emit('ha2);emit('h01);emit('h00); // LDX #1
        emit('hbf);emit('hff);emit('hff);emit('h00); // LDA long,X -> 010000
        emit('h9d);emit('hff);emit('hff); // STA abs,X DBR=1 -> 020000
        emit('h9e);emit('hff);emit('hff); // STZ same
        emit('hae);emit('h00);emit('h20); // LDX abs -> 012000
        emit('ha4);emit('h00);            // LDY dp -> 001200
        emit('h9a);emit('h3b);            // TXS / TSC
        initial_native={7'b0,1'b0,8'h00,8'h00,8'h01,16'h8000,16'b0,16'h01ff,16'b0,16'b0,16'b0};
        initial_emu={7'b0,1'b1,8'h30,8'h00,8'h01,16'h9000,16'h1200,16'h01ff,16'b0,16'h0001,16'hbe77};
        mem['h10000]='h34;mem['h10001]='h12;mem['h12000]='h80;mem['h12001]=0;
        at='h9000;emit('h95);emit('hff); // E, D aligned: STA dp,X wraps to 001200
        emit('hb5);emit('hff);            // LDA same byte, high A retained
        emit('heb);                       // XBA tests low-byte N/Z
        repeat(2)@(negedge clk);reset=0;bus_ready=1;
        repeat(2)@(negedge clk);bus_ready=0;
        for(pass=0;pass<2;pass=pass+1)begin
            mem['h1400]=8'h55;mem['h1401]=8'haa;
            mem['h20000]=8'h55;mem['h20001]=8'haa;
            mem['h1200]=0;mem['h1201]=8'h80;
            restore(initial_native);
            repeat(4)instruction();
            instruction();
            if({mem['h1401],mem['h1400]}!==16'hbeef)$fatal(1,"native direct address");
            repeat(4)instruction();
            instruction();
            if(checkpoint[15:0]!==16'h1234)$fatal(1,"long index bank carry");
            instruction();
            if({mem['h20001],mem['h20000]}!==16'h1234)$fatal(1,"absolute indexed store bank carry");
            instruction();
            if({mem['h20001],mem['h20000]}!==0)$fatal(1,"STZ width");
            repeat(4)instruction();
            if(checkpoint[79:64]!==16'h1200||checkpoint[63:48]!==16'h0080||
                checkpoint[47:32]!==16'h8000||checkpoint[31:16]!==16'h0080||
                checkpoint[15:0]!==16'h0080||checkpoint[119:112]!==0)
                $fatal(1,"native final checkpoint %h",checkpoint);
            if(pass==0)final_native=checkpoint;
            else if(checkpoint!==final_native)$fatal(1,"native replay mismatch");
            restore(initial_emu);instruction();
            if(mem['h1200]!==8'h77||mem['h1201]!==8'h80)
                $fatal(1,"emulation indexed page wrap");
            instruction();instruction();
            if(checkpoint[15:0]!==16'h77be||checkpoint[119:112]!==8'hb0)
                $fatal(1,"emulation XBA/width checkpoint %h",checkpoint);
            if(pass==0)final_emu=checkpoint;
            else if(checkpoint!==final_emu)$fatal(1,"emulation replay mismatch");
        end
        if(writes!=14)$fatal(1,"unexpected writes %d",writes);
        $display("PASS native direct/indexed bank carry and width; emulation page wrapping and XBA; two replay schedules, %0d actual RAM byte writes",writes);
        $finish;
    end
endmodule
