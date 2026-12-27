module interrupt_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,initial_native,initial_emu,final_native;
    logic [7:0] mem[0:131071];
    logic [63:0] retained_stack;
    integer cycle=0,pass,writes=0,i;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<131072?mem[bus_addr]:8'hff;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)begin
        if(bus_addr>=131072)$fatal(1,"unexpected write address");
        mem[bus_addr]<=bus_wdata;writes<=writes+1;
    end
    task automatic restore(input logic[127:0] value);
        begin
            // Restore has precedence even over both pending interrupts and a step.
            if(!idle)$fatal(1,"restore outside boundary");
            restore_state=value;restore_valid=1;irq_level=1;nmi_pending=1;step=1;
            @(negedge clk);restore_valid=0;irq_level=0;nmi_pending=0;step=0;
            if(!restore_accepted||interrupt_accepted!=0||checkpoint!==value)
                $fatal(1,"restore/event priority");
        end
    endtask
    task automatic instruction(input logic irq,nmi,input logic[1:0] accepted);
        integer elapsed;
        begin
            if(!idle||fault)$fatal(1,"invalid instruction start");
            irq_level=irq;nmi_pending=nmi;step=1;bus_ready=0;
            @(negedge clk);step=0;elapsed=0;
            if(interrupt_accepted!==accepted)$fatal(1,"boundary event expected=%0d got=%0d",accepted,interrupt_accepted);
            while(!done)begin
                // Event inputs may change during stalls. Neither one is
                // sampled again until a new instruction boundary.
                irq_level=~irq_level;nmi_pending=~nmi_pending;
                bus_ready=((cycle+pass*2)%5)!=0;
                cycle=cycle+1;elapsed=elapsed+1;
                @(negedge clk);
                if(interrupt_accepted!=0||elapsed>80)$fatal(1,"interrupt accepted busy or timeout");
            end
            irq_level=0;nmi_pending=0;bus_ready=0;
            if(!idle||fault)$fatal(1,"instruction trap");
        end
    endtask
    task automatic state(input logic[7:0] bank,input logic[15:0] pc,sp,input logic[7:0] flags);
        if(checkpoint[111:104]!==bank||checkpoint[95:80]!==pc||
            checkpoint[63:48]!==sp||checkpoint[119:112]!==flags||
            checkpoint[103:96]!==8'h02)
            $fatal(1,"state bank/pc/sp/p/DBR mismatch %h",checkpoint);
    endtask
    initial begin #1000000;$fatal(1,"watchdog");end
    initial begin
        // Native BRK/COP and an NMI nested inside the BRK handler.
        // The handler PCs point at original NOP/RTI bytes.
        mem['hfffc]=0;mem['hfffd]=8'h80;
        mem['hffe6]=0;mem['hffe7]=8'h90;
        mem['hffe4]=8'h20;mem['hffe5]=8'h90;
        mem['hffea]=8'h10;mem['hffeb]=8'h90;
        mem['hffee]=8'h30;mem['hffef]=8'h90;
        mem['hfffe]=8'h40;mem['hffff]=8'h90;
        mem['hfff4]=8'h50;mem['hfff5]=8'h90;
        mem['hfffa]=8'h60;mem['hfffb]=8'h90;
        mem['h18000]=0;mem['h18001]=8'h99;
        mem['h18002]=2;mem['h18003]=8'hab;mem['h18004]=8'hea;
        mem['h8002]=2;mem['h8003]=8'h73;mem['h8004]=8'hea;
        mem['h9000]=8'h40;mem['h9010]=8'hea;mem['h9011]=8'h40;
        mem['h9020]=8'h40;mem['h9030]=8'h40;
        mem['h9040]=8'h40;mem['h9050]=8'h40;mem['h9060]=8'h40;
        initial_native={7'b0,1'b0,8'h08,8'h01,8'h02,16'h8000,16'b0,16'h01ff,16'h5678,16'h1234,16'h9abc};
        initial_emu={7'b0,1'b1,8'h38,8'h01,8'h02,16'h8000,16'b0,16'h0100,16'h0078,16'h0034,16'h9abc};
        repeat(2)@(negedge clk);reset=0;bus_ready=1;
        repeat(2)@(negedge clk);bus_ready=0;
        for(pass=0;pass<2;pass=pass+1)begin
            for(i='h1f0;i<='h1ff;i=i+1)mem[i]=8'hcc;
            restore(initial_native);
            instruction(0,0,0);state(0,16'h9000,16'h01fb,8'h04);
            if({mem['h1ff],mem['h1fe],mem['h1fd],mem['h1fc]}!==32'h01800208)$fatal(1,"BRK stack");
            instruction(1,1,2);state(0,16'h9010,16'h01f7,8'h04);
            if({mem['h1fb],mem['h1fa],mem['h1f9],mem['h1f8]}!==32'h00900004)$fatal(1,"NMI stack/priority");
            instruction(1,0,0);state(0,16'h9011,16'h01f7,8'h04);
            instruction(1,0,0);state(0,16'h9000,16'h01fb,8'h04);
            instruction(1,0,0);state(1,16'h8002,16'h01ff,8'h08);
            instruction(0,0,0);state(0,16'h9020,16'h01fb,8'h04);
            if({mem['h1ff],mem['h1fe],mem['h1fd],mem['h1fc]}!==32'h01800408)$fatal(1,"COP stack");
            instruction(0,0,0);state(1,16'h8004,16'h01ff,8'h08);
            instruction(1,0,1);state(0,16'h9030,16'h01fb,8'h04);
            if({mem['h1ff],mem['h1fe],mem['h1fd],mem['h1fc]}!==32'h01800408)$fatal(1,"IRQ saved next PC");
            instruction(1,0,0);state(1,16'h8004,16'h01ff,8'h08);
            instruction(0,0,0);state(1,16'h8005,16'h01ff,8'h08);
            if(checkpoint[47:0]!==48'h567812349abc)$fatal(1,"register corruption");
            if(pass==0)begin final_native=checkpoint;
                retained_stack={mem['h1ff],mem['h1fe],mem['h1fd],mem['h1fc],mem['h1fb],mem['h1fa],mem['h1f9],mem['h1f8]};
            end else if(checkpoint!==final_native||
                {mem['h1ff],mem['h1fe],mem['h1fd],mem['h1fc],mem['h1fb],mem['h1fa],mem['h1f9],mem['h1f8]}!==retained_stack)
                $fatal(1,"replayed native interrupt diverged");
        end
        // E-mode page wrapping, bit 4 status marker, no PBR push/pull.
        restore(initial_emu);
        instruction(0,0,0);state(0,16'h9040,16'h01fd,8'h34);
        if({mem['h100],mem['h1ff],mem['h1fe]}!==24'h800238)$fatal(1,"emulation BRK stack");
        instruction(0,0,0);state(0,16'h8002,16'h0100,8'h38);
        instruction(0,0,0);state(0,16'h9050,16'h01fd,8'h34);
        if({mem['h100],mem['h1ff],mem['h1fe]}!==24'h800438)$fatal(1,"emulation COP stack");
        instruction(0,0,0);state(0,16'h8004,16'h0100,8'h38);
        instruction(1,0,1);state(0,16'h9040,16'h01fd,8'h34);
        if({mem['h100],mem['h1ff],mem['h1fe]}!==24'h800428)$fatal(1,"emulation hardware status B");
        instruction(0,0,0);state(0,16'h8004,16'h0100,8'h38);
        instruction(1,1,2);state(0,16'h9060,16'h01fd,8'h34);
        if({mem['h100],mem['h1ff],mem['h1fe]}!==24'h800428)$fatal(1,"emulation NMI");
        instruction(0,0,0);state(0,16'h8004,16'h0100,8'h38);
        instruction(0,0,0);state(0,16'h8005,16'h0100,8'h38);
        if(writes!=44)$fatal(1,"write count %0d",writes);
        $display("PASS nested native BRK/NMI, COP/IRQ/RTI replay and emulation stack wrap, 44 actual stack writes; restore priority and boundary fencing");
        $finish;
    end
endmodule
