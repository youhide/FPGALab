module alu_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,initial_native,initial_emu,final_state;
    logic [7:0] mem[0:196607];
    integer pass,cycle=0,at;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<196608?mem[bus_addr]:8'hff;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)
        $fatal(1,"ALU memory operand unexpectedly wrote %h",bus_addr);
    task automatic emit(input logic[7:0] v);
        begin mem[at]=v;at=at+1;end
    endtask
    task automatic restore(input logic[127:0] value);
        begin restore_state=value;restore_valid=1;@(negedge clk);restore_valid=0;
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
                if(elapsed>80)$fatal(1,"timeout");
            end
            bus_ready=0;
            if(!idle||fault!==expect_fault)$fatal(1,"unexpected fault %b PC=%h",fault,checkpoint[95:80]);
        end
    endtask
    task automatic expect_state(input logic[15:0] a,input logic[7:0] p);
        if(checkpoint[15:0]!==a||checkpoint[119:112]!==p)
            $fatal(1,"A/P expected %h/%h got %h/%h",a,p,checkpoint[15:0],checkpoint[119:112]);
    endtask
    initial begin #1000000;$fatal(1,"watchdog");end
    initial begin
        mem['hfffc]=0;mem['hfffd]='h80;
        at='h8000;emit('h05);emit('h04);          // ORA dp
        emit('h2f);emit(0);emit('h30);emit(1);  // AND long
        emit('h52);emit('h10);                  // EOR (dp)
        emit('h18);                             // CLC
        emit('h7d);emit('hff);emit('hff);       // ADC abs,X, bank carry
        emit('hd1);emit('h10);                  // CMP (dp),Y
        emit('he3);emit(2);                     // SBC sr,S
        emit('hf8);emit('h65);emit('h04);       // SED; ADC dp traps
        at='h9000;emit('h65);emit('h05);        // E-mode ADC dp 007f+1
        initial_native={7'b0,1'b0,8'h00,8'h00,8'h01,16'h8000,16'h1200,16'h01fe,16'h0002,16'h0001,16'h0f00};
        initial_emu={7'b0,1'b1,8'h30,8'h00,8'h01,16'h9000,16'h1200,16'h01ff,16'b0,16'b0,16'hbe7f};
        mem['h1204]='hf0;mem['h1205]=1; // native ORA uses 01f0, yielding 0ff0; E reads 01.
        mem['h13000]='h0f;mem['h13001]='hff;
        mem['h1210]=4;mem['h1211]='h30;
        mem['h13004]='h0f;mem['h13005]=0;
        mem['h20000]='hf1;mem['h20001]=0;
        mem['h13006]=0;mem['h13007]='h10;
        mem['h0200]=1;mem['h0201]=0;
        repeat(2)@(negedge clk);reset=0;bus_ready=1;
        repeat(2)@(negedge clk);bus_ready=0;
        for(pass=0;pass<2;pass=pass+1)begin
            restore(initial_native);
            instruction(0);expect_state('h0ff0,0);
            instruction(0);expect_state('h0f00,0);
            instruction(0);expect_state('h0f0f,0);
            instruction(0);instruction(0);expect_state('h1000,0);
            instruction(0);expect_state('h1000,3);
            instruction(0);expect_state('h0fff,1);
            instruction(0);expect_state('h0fff,9);
            instruction(1);expect_state('h0fff,9);
            if(pass==0)final_state=checkpoint;
            else if(checkpoint!==final_state)$fatal(1,"native ALU replay mismatch");
            restore(initial_emu);instruction(0);expect_state('hbe80,'hf0);
        end
        $display("PASS six memory ALU families, cross-bank/indexed pointers, native and emulation flags, decimal fail-closed and two replay schedules");
        $finish;
    end
endmodule
