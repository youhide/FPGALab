module tb;
    logic clk=0, reset=1, step=0, idle, done, fault;
    logic bus_valid,bus_write,bus_ready=0,restore_valid=0,restore_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata=0;
    logic [127:0] restore_state=0,checkpoint;
    logic irq_level=0,nmi_pending=0;logic [1:0] interrupt_accepted;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    integer fd,n,got,i,j,k,pass,hold_cycles,count,expected_fault,writes=0,reads=0;
    integer expected_count=968672,cycles=0,refused_busy=0,expected_irq,expected_nmi,expected_accept;
    integer irq_count=0,nmi_count=0,masked_count=0,held_steps=0;
    logic [127:0] start_state,end_state;
    logic [23:0] addr[0:7];
    logic wr[0:7];
    logic [7:0] data[0:7];
    string filename;
    task automatic check_bus(input integer index);
        if(!bus_valid || bus_addr!==addr[index] || bus_write!==wr[index] ||
            (wr[index] && bus_wdata!==data[index]))
            $fatal(1,"case=%0d pass=%0d bus=%0d expected %h/%b/%h got %h/%b/%h valid=%b",i,pass,index,addr[index],wr[index],data[index],bus_addr,bus_write,bus_wdata,bus_valid);
    endtask
    initial begin
        if(!$value$plusargs("vectors=%s",filename)) $fatal(1,"missing vectors");
        fd=$fopen(filename,"r");
        if($value$plusargs("count=%d",expected_count))begin end
        got=$fscanf(fd,"%d",n); if(got!=1||n!=expected_count) $fatal(1,"invalid count");
        repeat(2) @(negedge clk); reset=0;
        // Reset vector, explicitly stalled; no instruction can start first.
        if(bus_addr!==24'h00fffc||!bus_valid||bus_write) $fatal(1,"reset vector low");
        repeat(3) @(negedge clk);
        bus_rdata=8'h34;bus_ready=1;
        @(negedge clk);
        if(bus_addr!==24'h00fffd||!bus_valid||bus_write) $fatal(1,"reset vector high");
        bus_rdata=8'h12;
        @(negedge clk);bus_ready=0;
        if(!idle||checkpoint[95:80]!==16'h1234||checkpoint[119:112]!==8'h34||checkpoint[120]!==1)
            $fatal(1,"reset state %h",checkpoint);
        // A noncanonical checkpoint must not change live state.
        start_state=checkpoint;
        restore_state=checkpoint|128'h80000000000000000000000000000000;
        restore_valid=1; @(negedge clk);restore_valid=0;
        if(restore_accepted||checkpoint!==start_state)$fatal(1,"noncanonical accepted");
        restore_state=checkpoint|128'h06000000000000000000000000000000;
        restore_valid=1;@(negedge clk);restore_valid=0;
        if(restore_accepted||checkpoint!==start_state)$fatal(1,"simultaneous waiting/stopped accepted");
        for(i=0;i<n;i=i+1)begin
            got=$fscanf(fd,"%h %h %d %d %d %d %d",start_state,end_state,expected_fault,count,expected_irq,expected_nmi,expected_accept);
            if(got!=7||count<0||count>8) $fatal(1,"bad vector %0d",i);
            for(j=0;j<count;j=j+1)begin
                got=$fscanf(fd,"%h %b %h",addr[j],wr[j],data[j]);
                if(got!=3)$fatal(1,"bad trace");
            end
            // Restore and run each same checkpoint twice, with different
            // bus stalls. The instruction-level and byte traces must agree.
            for(pass=0;pass<2;pass=pass+1)begin
                restore_valid=1;restore_state=start_state;
                @(negedge clk);restore_valid=0;
                if(!restore_accepted||checkpoint!==start_state||fault||!idle)$fatal(1,"restore %0d %h %h",i,checkpoint,start_state);
                irq_level=expected_irq[0];nmi_pending=expected_nmi[0];
                step=1;@(negedge clk);step=0;
                if(interrupt_accepted!==expected_accept[1:0])$fatal(1,"boundary event case=%0d actual=%0d expected=%0d",i,interrupt_accepted,expected_accept);
                if(expected_accept==1)irq_count=irq_count+1;
                else if(expected_accept==2)nmi_count=nmi_count+1;
                else if(expected_irq&&count!=0)masked_count=masked_count+1;
                if(count==0)held_steps=held_steps+1;
                for(j=0;j<count;j=j+1)begin
                    check_bus(j);
                    hold_cycles=(i+j*3+pass*2)%5;
                    bus_ready=0;bus_rdata=data[j];
                    for(k=0;k<hold_cycles;k=k+1)begin
                        restore_valid=1;restore_state=~start_state;
                        irq_level=~irq_level;nmi_pending=~nmi_pending;
                        @(negedge clk);restore_valid=0;
                        if(restore_accepted||done||interrupt_accepted!=0) $fatal(1,"busy restore/retire/event accepted");
                        refused_busy=refused_busy+1;cycles=cycles+1;check_bus(j);
                    end
                    bus_ready=1;
                    @(negedge clk);bus_ready=0;cycles=cycles+1;
                    if(interrupt_accepted!=0)$fatal(1,"event accepted mid-instruction");
                    if(wr[j]) writes=writes+1;else reads=reads+1;
                    if(j<count-1&&(done||idle))$fatal(1,"premature retire");
                end
                if(!done||!idle||bus_valid||fault!==expected_fault[0]||checkpoint!==end_state)
                    $fatal(1,"case %0d pass %0d wanted %h fault=%0d got %h fault=%b idle=%b",i,pass,end_state,expected_fault,checkpoint,fault,idle);
            end
        end
        $fclose(fd);
        $display("PASS %0d vectors x2; %0d reads, %0d writes, %0d stalled cycles with rejected restore; %0d bus cycles",n,reads,writes,refused_busy,cycles);
        $display("PASS %0d IRQ events, %0d NMI events, %0d masked IRQ boundaries; %0d zero-bus held steps (two schedules)",irq_count,nmi_count,masked_count,held_steps);
        $finish;
    end
endmodule
