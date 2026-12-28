module boundary_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata,bank1,top;
    logic [127:0] restore_state=0,checkpoint;
    logic [7:0] mem[0:65535];
    integer cycle=0,writes=0;
    logic [23:0] write_addr[0:31];
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr==24'h010000 ? bank1 : bus_addr==24'hffffff ? top :
        bus_addr[23:16]==0 ? mem[bus_addr[15:0]]:8'hxx;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)begin
        if(bus_addr==24'h010000)bank1<=bus_wdata;
        else if(bus_addr==24'hffffff)top<=bus_wdata;
        else if(bus_addr[23:16]==0)mem[bus_addr[15:0]]<=bus_wdata;
        else $fatal(1,"unexpected address");
        write_addr[writes]<=bus_addr;writes<=writes+1;
    end
    task automatic restore(input logic [15:0] a,pc);
        begin
            restore_state={7'b0,1'b0,8'b0,8'b0,8'b0,pc,16'hffff,16'hffff,16'b0,16'b0,a};
            restore_valid=1;@(negedge clk);restore_valid=0;
            if(!restore_accepted||checkpoint!==restore_state||fault)$fatal(1,"restore");
        end
    endtask
    task automatic instruction;
        integer elapsed;
        begin
            step=1;@(negedge clk);step=0;elapsed=0;
            while(!done)begin
                bus_ready=(cycle%4)!=0;cycle=cycle+1;elapsed=elapsed+1;@(negedge clk);
                if(elapsed>60)$fatal(1,"timeout");
            end
            bus_ready=0;if(!idle||fault)$fatal(1,"fault");
        end
    endtask
    task automatic a_eq(input logic[15:0] a);
        if(checkpoint[15:0]!==a)$fatal(1,"A=%h expected=%h",checkpoint[15:0],a);
    endtask
    initial begin #100000;$fatal(1,"watchdog");end
    initial begin
        mem['hfffc]=0;mem['hfffd]=0;
        mem['h8000]='ha5;mem['h8001]=0;           // LDA dp at bank-zero end
        mem['h8010]='had;mem['h8011]='hff;mem['h8012]='hff; // LDA abs
        mem['h8020]='haf;mem['h8021]='hff;mem['h8022]='hff;mem['h8023]='hff; // long
        mem['h8030]='ha3;mem['h8031]=0;           // stack-relative
        mem['h8040]='h85;mem['h8041]=0;           // STA dp
        mem['h8050]='h8d;mem['h8051]='hff;mem['h8052]='hff; // STA abs
        mem['h8060]='h8f;mem['h8061]='hff;mem['h8062]='hff;mem['h8063]='hff; // STA long
        mem['h8070]='he6;mem['h8071]=0;           // INC dp
        repeat(2)@(negedge clk);reset=0;bus_ready=1;
        repeat(2)@(negedge clk);bus_ready=0;
        for(integer pass=0;pass<2;pass=pass+1)begin
            mem['hffff]='h34;mem[0]='h12;bank1='h56;top='h9a;
            restore(0,'h8000);instruction();a_eq('h1234);
            restore(0,'h8010);instruction();a_eq('h5634);
            restore(0,'h8020);instruction();a_eq('h129a);
            restore(0,'h8030);instruction();a_eq('h1234);
            restore('h5678,'h8040);instruction();
            if(mem[0]!==8'h56||mem['hffff]!==8'h78||bank1!==8'h56)$fatal(1,"dp store");
            restore('h9abc,'h8050);instruction();
            if(bank1!==8'h9a||mem['hffff]!==8'hbc||mem[0]!==8'h56)$fatal(1,"abs store");
            restore('hdef0,'h8060);instruction();
            if(top!==8'hf0||mem[0]!==8'hde||bank1!==8'h9a)$fatal(1,"24-bit wrap");
            mem['hffff]='hff;mem[0]='h12;
            restore(0,'h8070);instruction();
            if(mem['hffff]!==0||mem[0]!==8'h13||bank1!==8'h9a)$fatal(1,"RMW bank-zero wrap");
            if(write_addr[writes-2]!==24'h000000||write_addr[writes-1]!==24'h00ffff)$fatal(1,"RMW ordering");
        end
        if(writes!=16)$fatal(1,"write count");
        $display("PASS direct/stack bank-zero wrap, absolute/long carry and 24-bit wrap, 16 actual stores incl RMW high then low");
        $finish;
    end
endmodule
