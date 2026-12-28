module block_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0,restore_valid=0,restore_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata=0;
    logic [127:0] restore_state=0,checkpoint;
    logic irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    integer fd,n,got,i,j,k,m,pass,hold,steps,moves=0,reads=0,writes=0,stalls=0;
    logic [127:0] start_state,end_state;
    logic [23:0] addr[0:4999];
    logic wr[0:4999];
    logic [7:0] data[0:4999];
    logic [15:0] expected_a,expected_pc;
    string filename;
    task automatic check(input integer index);
        if(!bus_valid||bus_addr!==addr[index]||bus_write!==wr[index]||(wr[index]&&bus_wdata!==data[index]))
            $fatal(1,"program=%0d move=%0d phase=%0d expected %h/%b/%h got %h/%b/%h",i,m,index%5,addr[index],wr[index],data[index],bus_addr,bus_write,bus_wdata);
    endtask
    initial begin
        if(!$value$plusargs("vectors=%s",filename))$fatal(1,"missing vectors");
        fd=$fopen(filename,"r");
        got=$fscanf(fd,"%d",n);if(got!=1||n!=400)$fatal(1,"case count");
        repeat(2)@(negedge clk);reset=0;bus_ready=1;repeat(2)@(negedge clk);bus_ready=0;
        for(i=0;i<n;i=i+1)begin
            got=$fscanf(fd,"%h %h %d",start_state,end_state,steps);
            if(got!=3||steps<1||steps>1000)$fatal(1,"bad moves");
            for(j=0;j<steps*5;j=j+1)begin
                got=$fscanf(fd,"%h %b %h",addr[j],wr[j],data[j]);
                if(got!=3)$fatal(1,"bad trace");
            end
            for(pass=0;pass<2;pass=pass+1)begin
                restore_valid=1;restore_state=start_state;@(negedge clk);restore_valid=0;
                if(!restore_accepted||checkpoint!==start_state||!idle||fault)$fatal(1,"restore");
                for(m=0;m<steps;m=m+1)begin
                    step=1;@(negedge clk);step=0;
                    for(j=m*5;j<m*5+5;j=j+1)begin
                        check(j);bus_rdata=data[j];bus_ready=0;
                        hold=(j+i+pass*2)%4;
                        for(k=0;k<hold;k=k+1)begin
                            restore_valid=1;restore_state=~start_state;
                            @(negedge clk);restore_valid=0;stalls=stalls+1;
                            if(restore_accepted||done)$fatal(1,"restore or retire while busy");
                            check(j);
                        end
                        bus_ready=1;@(negedge clk);bus_ready=0;
                        if(wr[j])writes=writes+1;else reads=reads+1;
                        if(j<m*5+4&&(done||idle))$fatal(1,"early byte retire");
                    end
                    expected_a=start_state[15:0]-16'(m+1);
                    expected_pc=m==steps-1?end_state[95:80]:start_state[95:80];
                    if(!done||!idle||fault||checkpoint[15:0]!==expected_a||checkpoint[95:80]!==expected_pc)
                        $fatal(1,"move boundary program %0d move %0d",i,m);
                    moves=moves+1;
                end
                if(checkpoint!==end_state)$fatal(1,"final program %0d got %h expected %h",i,checkpoint,end_state);
            end
        end
        $display("PASS %0d complete external move programs x2, %0d byte boundaries, %0d reads, %0d writes and %0d busy restore refusals",n,moves,reads,writes,stalls);
        $finish;
    end
endmodule
