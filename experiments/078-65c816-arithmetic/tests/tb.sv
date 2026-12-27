module tb;
    logic clk=0, reset=1, step=0, idle, done, fault;
    logic bus_valid,bus_write,bus_ready=0,restore_valid=0,restore_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata=0;
    logic [127:0] restore_state=0,checkpoint;
    cpu816 dut(.*);
    always #5 clk=~clk;
    integer fd,n,got,i,j,k,pass,hold_cycles,count,expected_fault,writes=0,reads=0;
    integer cycles=0,refused_busy=0;
    logic [127:0] start_state,end_state;
    logic [23:0] addr[0:6];
    logic wr[0:6];
    logic [7:0] data[0:6];
    string filename;
    task automatic check_bus(input integer index);
        if(!bus_valid || bus_addr!==addr[index] || bus_write!==wr[index] ||
            (wr[index] && bus_wdata!==data[index]))
            $fatal(1,"case=%0d pass=%0d bus=%0d expected %h/%b/%h got %h/%b/%h valid=%b",i,pass,index,addr[index],wr[index],data[index],bus_addr,bus_write,bus_wdata,bus_valid);
    endtask
    initial begin
        if(!$value$plusargs("vectors=%s",filename)) $fatal(1,"missing vectors");
        fd=$fopen(filename,"r");
        got=$fscanf(fd,"%d",n); if(got!=1||n!=159072) $fatal(1,"invalid count");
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
        for(i=0;i<n;i=i+1)begin
            got=$fscanf(fd,"%h %h %d %d",start_state,end_state,expected_fault,count);
            if(got!=4||count<1||count>7) $fatal(1,"bad vector %0d",i);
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
                step=1;@(negedge clk);step=0;
                for(j=0;j<count;j=j+1)begin
                    check_bus(j);
                    hold_cycles=(i+j*3+pass*2)%5;
                    bus_ready=0;bus_rdata=data[j];
                    for(k=0;k<hold_cycles;k=k+1)begin
                        restore_valid=1;restore_state=~start_state;
                        @(negedge clk);restore_valid=0;
                        if(restore_accepted||done) $fatal(1,"busy restore/retire");
                        refused_busy=refused_busy+1;cycles=cycles+1;check_bus(j);
                    end
                    bus_ready=1;
                    @(negedge clk);bus_ready=0;cycles=cycles+1;
                    if(wr[j]) writes=writes+1;else reads=reads+1;
                    if(j<count-1&&(done||idle))$fatal(1,"premature retire");
                end
                if(!done||!idle||bus_valid||fault!==expected_fault[0]||checkpoint!==end_state)
                    $fatal(1,"case %0d pass %0d wanted %h fault=%0d got %h fault=%b idle=%b",i,pass,end_state,expected_fault,checkpoint,fault,idle);
            end
        end
        $fclose(fd);
        $display("PASS %0d vectors x2; %0d reads, %0d writes, %0d stalled cycles with rejected restore; %0d bus cycles",n,reads,writes,refused_busy,cycles);
        $finish;
    end
endmodule
