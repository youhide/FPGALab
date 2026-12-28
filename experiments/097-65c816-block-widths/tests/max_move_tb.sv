module max_move_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint;
    logic reverse_mode=0;
    logic [7:0] mem[0:65535];
    integer writes=0,cycle=0;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    function automatic [7:0] pattern(input logic[15:0] addr);
        pattern=addr[15:8]^addr[7:0]^8'ha5;
    endfunction
    always @* begin
        bus_rdata=8'hxx;
        case(bus_addr)
            24'h00fffc:bus_rdata=0;
            24'h00fffd:bus_rdata=0;
            24'h028000:bus_rdata=reverse_mode?8'h44:8'h54;
            24'h028001:bus_rdata=0;
            24'h028002:bus_rdata=1;
            default:if(bus_addr[23:16]==1)bus_rdata=pattern(bus_addr[15:0]);
        endcase
    end
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)begin
        if(bus_addr[23:16]!=0)$fatal(1,"unexpected destination bank");
        if(bus_addr[15:0]!==16'(reverse_mode?255-(writes%256):writes%65536)||
            bus_wdata!==pattern(bus_addr[15:0]))$fatal(1,"bad write %0d %h %h",writes,bus_addr,bus_wdata);
        mem[bus_addr[15:0]]<=bus_wdata;writes<=writes+1;
    end
    task automatic setup(input logic emu);
        begin
            reverse_mode=emu;
            restore_state={7'b0,emu,emu?8'h30:8'h00,8'h02,8'h00,16'h8000,16'b0,16'h01ff,
                emu?16'h00ff:16'h0000,emu?16'h00ff:16'h0000,16'hffff};
            restore_valid=1;@(negedge clk);restore_valid=0;
            if(!restore_accepted||checkpoint!==restore_state||fault)$fatal(1,"restore");
        end
    endtask
    task automatic move_byte;
        integer elapsed;
        begin
            step=1;@(negedge clk);step=0;elapsed=0;
            while(!done)begin
                bus_ready=(cycle%4)!=0;cycle=cycle+1;elapsed=elapsed+1;@(negedge clk);
                if(elapsed>32)$fatal(1,"timeout");
            end
            bus_ready=0;
            if(!idle||fault)$fatal(1,"move fault");
        end
    endtask
    initial begin
        repeat(2)@(negedge clk);reset=0;bus_ready=1;repeat(2)@(negedge clk);bus_ready=0;
        for(integer mode=0;mode<2;mode=mode+1)begin
            setup(mode[0]);
            for(integer i=0;i<65536;i=i+1)begin
                move_byte();
                if(checkpoint[15:0]!==16'(65534-i)||
                    checkpoint[95:80]!==(i==65535?16'h8003:16'h8000))$fatal(1,"count/PC %0d",i);
            end
            if(checkpoint[15:0]!==16'hffff||
                checkpoint[31:16]!==(mode==0?16'h0000:16'h00ff)||
                checkpoint[47:32]!==(mode==0?16'h0000:16'h00ff))$fatal(1,"final registers");
            for(integer j=0;j<65536;j=j+1)
                if(mem[j]!==pattern(16'(j)))$fatal(1,"RAM %0d",j);
        end
        if(writes!=131072)$fatal(1,"write count");
        $display("PASS full 65536-byte native MVN and emulation MVP, 131072 successive actual writes, complete RAM and final count/PC/index checks");
        $finish;
    end
endmodule
