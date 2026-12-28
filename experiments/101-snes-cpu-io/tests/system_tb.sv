module system_tb;
    logic clk=0;always #5 clk=!clk;
    logic reset=1,step=0;
    wire idle,done,fault,rejected;
    wire [127:0] cpu_state;
    wire [96:0] device_state;
    logic restore_valid=0;
    logic [127:0] restore_cpu=0;
    logic [96:0] restore_devices=0;
    wire restore_accepted;
    logic vblank=0,hblank=0,dot_tick=0;
    logic [8:0] hcount=0,vcount=0;
    logic [11:0] pad1=12'h801,pad2=12'h402;
    wire [1:0] interrupt_accepted;
    wire ram_valid,ram_write,rom_valid;
    wire [16:0] ram_address;
    wire [7:0] ram_wdata;
    wire [21:0] rom_address;
    logic ram_ready=1,rom_ready=1;
    logic [7:0] ram[0:131071],before_ram[0:131071],after_ram[0:131071];
    logic [7:0] rom[0:32767];
    wire [7:0] ram_rdata=ram[ram_address],rom_rdata=rom[rom_address[14:0]];
    snes_cpu_system dut(.*);
    integer writes=0,accepted_nmi=0,accepted_irq=0,steps=0,cycle=0,i,idx,timeout;
    always @(posedge clk) if(!reset) begin
        cycle<=cycle+1;
        if(ram_valid&&ram_ready&&ram_write)begin ram[ram_address]<=ram_wdata;writes<=writes+1;end
        if(interrupt_accepted==2)accepted_nmi<=accepted_nmi+1;
        if(interrupt_accepted==1)accepted_irq<=accepted_irq+1;
        if(rejected)$fatal(1,"unexpected I/O refusal");
    end
    task tick;begin @(posedge clk);#1;end endtask
    task emit(input [7:0] d);begin rom[idx]=d;idx=idx+1;end endtask
    task lda(input [7:0] x);begin emit('ha9);emit(x);end endtask
    task sta(input [15:0] x);begin emit('h8d);emit(x[7:0]);emit(x[15:8]);end endtask
    task load(input [15:0] x);begin emit('had);emit(x[7:0]);emit(x[15:8]);end endtask
    task instruction(input [1:0] expected);
      begin
        if(!idle||fault)$fatal(1,"not idle");
        @(negedge clk);step=1;tick();
        if(interrupt_accepted!==expected)$fatal(1,"boundary interrupt %0d expected %0d",interrupt_accepted,expected);
        @(negedge clk);step=0;timeout=0;
        while(!done)begin
            ram_ready=(cycle%3)!=0;rom_ready=(cycle%4)!=1;
            tick();@(negedge clk);timeout=timeout+1;
            if(timeout>120)$fatal(1,"instruction timeout");
        end
        ram_ready=1;rom_ready=1;steps=steps+1;
        if(fault||!idle)$fatal(1,"instruction failed");
      end
    endtask
    task wait_mode;
      begin
        timeout=0;
        while(!cpu_state[121])begin instruction(0);if(steps>100)$fatal(1,"WAI not reached");end
      end
    endtask
    logic [127:0] saved_cpu,final_cpu;
    logic [96:0] saved_devices,final_devices;
    task run_events;
      begin
        // NMI queued while CPU WAI holds, then accepted at next step.
        @(negedge clk);vblank=1;tick();instruction(2);
        while(cpu_state[95:80]!=16'h801b)begin
            // Main WAI return address is calculated from the original program.
            instruction(0);
            if(steps>100)$fatal(1,"NMI handler did not return PC=%h",cpu_state[95:80]);
        end
        @(negedge clk);vblank=0;tick();
        wait_mode();
        @(negedge clk);dot_tick=1;hcount=9'd5;vcount=9'd7;tick();@(negedge clk);dot_tick=0;
        instruction(1);
        while(!cpu_state[122])begin instruction(0);if(steps>100)$fatal(1,"STP not reached");end
      end
    endtask
    initial begin
        for(i=0;i<131072;i=i+1)ram[i]=0;
        for(i=0;i<32768;i=i+1)rom[i]='hea;
        // Original reset program sets timers and latch before WAI.
        idx=0;lda('h90);sta('h4200);lda(5);sta('h4207);lda(0);sta('h4208);
        lda(1);sta('h4016);lda(0);sta('h4016);
        emit('h58); // CLI
        emit('hcb); // WAI, return at $801b
        $display("NMI WAI return PC=%h",16'h8000+idx);
        emit('hcb); // second WAI
        emit('hdb); // STP
        idx='h100;load('h4210);sta('h20);load('h4016);sta('h21);emit('h40);
        idx='h200;load('h4211);sta('h22);load('h4017);sta('h23);emit('h40);
        rom['h7ffc]=0;rom['h7ffd]='h80;
        rom['h7ffa]=0;rom['h7ffb]='h81;
        rom['h7ffe]=0;rom['h7fff]='h82;
        repeat(2)tick();@(negedge clk);reset=0;
        while(!idle)tick();
        wait_mode();
        saved_cpu=cpu_state;saved_devices=device_state;
        for(i=0;i<131072;i=i+1)before_ram[i]=ram[i];
        run_events();
        if(ram[32]!==8'hc2||ram[33]!==8'h41||ram[34]!==8'hc2||ram[35]!==8'h5c)
            $fatal(1,"interrupt handler values %h %h %h %h",ram[32],ram[33],ram[34],ram[35]);
        final_cpu=cpu_state;final_devices=device_state;
        for(i=0;i<131072;i=i+1)after_ram[i]=ram[i];
        // Invalid CPU restore and invalid I/O reserved bits must not split state.
        @(negedge clk);restore_valid=1;restore_cpu=saved_cpu|(128'b1<<127);restore_devices=saved_devices;
        tick();if(restore_accepted||cpu_state!==final_cpu||device_state!==final_devices)$fatal(1,"invalid CPU restore changed state");
        @(negedge clk);restore_cpu=saved_cpu;restore_devices=saved_devices|(97'b1<<63);
        tick();if(restore_accepted||cpu_state!==final_cpu||device_state!==final_devices)$fatal(1,"invalid I/O restore changed state");
        @(negedge clk);restore_devices=saved_devices;
        for(i=0;i<131072;i=i+1)ram[i]=before_ram[i];
        tick();if(!restore_accepted||cpu_state!==saved_cpu||device_state!==saved_devices)$fatal(1,"coordinated restore");
        @(negedge clk);restore_valid=0;run_events();
        if(final_cpu!==cpu_state||final_devices!==device_state)$fatal(1,"replay state");
        for(i=0;i<131072;i=i+1)if(ram[i]!==after_ram[i])$fatal(1,"replay RAM %h",i);
        tick();
        if(accepted_nmi!=2||accepted_irq!=2)$fatal(1,"lost or duplicated interrupts %d/%d",accepted_nmi,accepted_irq);
        $display("integrated steps=%0d NMI=%0d IRQ=%0d writes=%0d CPU=%h devices=%h full RAM matched",steps,accepted_nmi,accepted_irq,writes,cpu_state,device_state);
        $finish;
    end
endmodule
