module alias_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint;
    logic [7:0] mem[0:65535];
    integer cycle=0,writes=0;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr[23:16]==0?mem[bus_addr[15:0]]:8'hxx;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready)begin
        if(bus_addr[23:16]!=0)$fatal(1,"unexpected bank");
        if(bus_write)begin mem[bus_addr[15:0]]<=bus_wdata;writes<=writes+1;end
    end
    task automatic restore(input logic e,input logic [15:0] pc,s,x);
        begin
            restore_state={5'b0,1'b0,1'b0,e,e?8'h30:8'h00,8'h00,8'h00,pc,16'b0,s,16'b0,x,16'b0};
            restore_valid=1;@(negedge clk);restore_valid=0;
            if(!restore_accepted||checkpoint!==restore_state||fault)$fatal(1,"restore");
        end
    endtask
    task automatic instruction;
        integer elapsed;
        begin
            step=1;@(negedge clk);step=0;elapsed=0;
            while(!done)begin
                bus_ready=(cycle%4)!=0;cycle=cycle+1;elapsed=elapsed+1;
                @(negedge clk);
                if(elapsed>50)$fatal(1,"timeout");
            end
            bus_ready=0;
            if(!idle||fault)$fatal(1,"fault");
        end
    endtask
    task automatic check_pc(input logic [15:0] pc,s);
        if(checkpoint[95:80]!==pc||checkpoint[63:48]!==s)$fatal(1,"PC/S %h %h expected %h %h",checkpoint[95:80],checkpoint[63:48],pc,s);
    endtask
    initial begin #100000;$fatal(1,"watchdog");end
    initial begin
        mem['hfffc]=0;mem['hfffd]=0;
        repeat(2)@(negedge clk);reset=0;bus_ready=1;
        repeat(2)@(negedge clk);bus_ready=0;
        for(integer pass=0;pass<2;pass=pass+1)begin
            // Native stack aliases the high instruction operand. The
            // low operand was already fetched; high sees the prior push.
            mem['h0200]='hfc;mem['h0201]=0;mem['h0202]='h99;
            mem['h0300]='h78;mem['h0301]='h56;
            restore(0,'h0200,'h0202,'h0100);
            instruction();check_pc('h5678,'h0200);
            if(mem['h0202]!==2||mem['h0201]!==2)$fatal(1,"native operand alias");
            // Emulation: pointer table aliases both newly pushed bytes.
            mem['h8000]='hfc;mem['h8001]='hfe;mem['h8002]=1;
            mem['h01ff]='haa;mem['h01fe]='hbb;
            restore(1,'h8000,'h01ff,0);
            instruction();check_pc('h8002,'h01fd);
            if(mem['h1ff]!==8'h80||mem['h1fe]!==2)$fatal(1,"emulation pointer alias");
        end
        $display("PASS indexed JSR reads its overwritten high operand and overwritten pointer table; two actual RAM replay schedules, %0d writes",writes);
        $finish;
    end
endmodule
