module scheduler_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted,irq_level=0,nmi_pending=0;
    logic [1:0] interrupt_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,initial_move,mid_move,final_move,wait_snapshot,stop_snapshot;
    logic [7:0] mem[0:131071];
    integer pass=0,cycle=0,writes=0,moves=0;
    cpu816_interrupt dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<131072?mem[bus_addr]:8'hff;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready&&bus_write)begin
        if(bus_addr>=131072)$fatal(1,"unexpected write");
        if(bus_addr>=24'h002000&&bus_addr<=24'h002002||bus_addr==24'h003000||bus_addr==24'h003001||bus_addr==24'h0000ff||bus_addr==24'h000000||bus_addr==24'h000001)moves<=moves+1;
        else if(bus_addr<24'h0001f0||bus_addr>24'h0001ff)$fatal(1,"unexpected write addr %h",bus_addr);
        mem[bus_addr]<=bus_wdata;writes<=writes+1;
    end
    task automatic restore(input logic[127:0] value);
        begin restore_state=value;restore_valid=1;@(negedge clk);restore_valid=0;
            if(!restore_accepted||checkpoint!==value||fault)$fatal(1,"restore failure");
        end
    endtask
    task automatic tick(input logic irq,nmi,input logic[1:0] accepted,input logic expect_fault);
        integer elapsed;
        begin
            if(!idle||fault)$fatal(1,"invalid start");
            step=1;irq_level=irq;nmi_pending=nmi;bus_ready=0;@(negedge clk);step=0;elapsed=0;
            irq_level=0;nmi_pending=0;
            if(interrupt_accepted!==accepted)$fatal(1,"interrupt acceptance mismatch");
            while(!done)begin
                bus_ready=((cycle+pass)%4)!=0;cycle=cycle+1;elapsed=elapsed+1;
                restore_valid=bus_valid&&bus_write;restore_state=~checkpoint;
                @(negedge clk);
                if(elapsed>100||restore_accepted)$fatal(1,"timeout or restore while busy");
            end
            restore_valid=0;bus_ready=0;
            if(!idle||fault!==expect_fault)$fatal(1,"unexpected fault");
        end
    endtask
    task automatic move_state(input logic[15:0] pc,a,x,y);
        if(checkpoint[95:80]!==pc||checkpoint[15:0]!==a||
           checkpoint[31:16]!==x||checkpoint[47:32]!==y||checkpoint[103:96]!==0)
            $fatal(1,"move state %h",checkpoint);
    endtask
    initial begin #1000000;$fatal(1,"watchdog");end
    initial begin
        mem['hfffc]=0;mem['hfffd]='h80;mem['hffea]=0;mem['hffeb]='h90;
        mem['h8000]='h54;mem['h8001]=0;mem['h8002]=1;
        mem['h8010]='h44;mem['h8011]=0;mem['h8012]=1;
        mem['h8100]='hcb;mem['h8101]='hea;mem['h8102]='hcb;mem['h8103]='hdb;
        mem['h8200]='h42;mem['h8201]='hbe;
        mem['h9000]='h40;
        mem['h1ffff]='h11;mem['h10000]='h22;mem['h10001]='h33;
        initial_move={7'b0,1'b0,8'h00,8'h00,8'h02,16'h8000,16'b0,16'h01ff,16'h2000,16'hffff,16'h0002};
        repeat(2)@(negedge clk);reset=0;bus_ready=1;repeat(2)@(negedge clk);bus_ready=0;
        for(pass=0;pass<2;pass=pass+1)begin
            mem['h2000]=0;mem['h2001]=0;mem['h2002]=0;
            restore(initial_move);tick(0,0,0,0);
            move_state('h8000,1,0,'h2001);mid_move=checkpoint;
            if(mem['h2000]!==8'h11)$fatal(1,"first block byte");
            tick(0,1,2,0);tick(0,0,0,0);
            if(checkpoint!==mid_move)$fatal(1,"block move interrupt RTI state");
            tick(0,0,0,0);move_state('h8000,0,1,'h2002);
            tick(0,0,0,0);move_state('h8003,'hffff,2,'h2003);
            if({mem['h2000],mem['h2001],mem['h2002]}!==24'h112233)$fatal(1,"MVN copy");
            if(pass==0)final_move=checkpoint;else if(checkpoint!==final_move)$fatal(1,"block replay mismatch");
            // Restore mid-instruction boundary and destination RAM,
            // then replay only the two remaining bytes.
            restore(mid_move);mem['h2001]=0;mem['h2002]=0;
            tick(0,0,0,0);tick(0,0,0,0);
            if(checkpoint!==final_move||{mem['h2000],mem['h2001],mem['h2002]}!==24'h112233)
                $fatal(1,"mid-block replay");
        end
        restore({7'b0,1'b0,8'h00,8'h00,8'h02,16'h8010,16'b0,16'h01ff,16'h3001,16'h0001,16'h0001});
        tick(0,0,0,0);move_state('h8010,0,0,'h3000);
        tick(0,0,0,0);move_state('h8013,'hffff,'hffff,'h2fff);
        if({mem['h3000],mem['h3001]}!==16'h2233)$fatal(1,"MVP copy");
        if(moves!=12)$fatal(1,"move writes %0d",moves);
        // 8-bit index width wraps independently from the full 16-bit count.
        mem['h100ff]='h55;mem['h10000]='h66;
        restore({7'b0,1'b0,8'h10,8'h00,8'h00,16'h8000,16'b0,16'h01ff,16'h00ff,16'h00ff,16'h0100});
        tick(0,0,0,0);move_state('h8000,'h00ff,0,0);
        tick(0,0,0,0);move_state('h8000,'h00fe,1,1);
        if(mem['hff]!==8'h55||mem[0]!==8'h66)$fatal(1,"8-bit MVN wrap");
        restore({7'b0,1'b1,8'h30,8'h00,8'h00,16'h8010,16'b0,16'h01ff,16'b0,16'b0,16'h0001});
        tick(0,0,0,0);move_state('h8010,0,'h00ff,'h00ff);
        tick(0,0,0,0);move_state('h8013,'hffff,'h00fe,'h00fe);
        if(mem[0]!==8'h66||mem['hff]!==8'h55||moves!=16)$fatal(1,"E MVP wrap");
        // WAI retains a checkpointed wait latch. A masked IRQ wakes it
        // without vectoring; NMI takes the normal path. STP ignores both.
        restore({7'b0,1'b0,8'h04,8'h00,8'h00,16'h8100,16'b0,16'h01ff,16'b0,16'b0,16'b0});
        tick(0,0,0,0);wait_snapshot=checkpoint;
        if(!checkpoint[121]||checkpoint[122]||checkpoint[95:80]!==16'h8101)$fatal(1,"WAI state");
        repeat(3)begin tick(0,0,0,0);if(checkpoint!==wait_snapshot||bus_valid)$fatal(1,"WAI hold");end
        tick(1,0,0,0);
        if(checkpoint[121]||checkpoint[95:80]!==16'h8102)$fatal(1,"masked IRQ wake");
        tick(0,0,0,0);tick(0,1,2,0);
        if(checkpoint[121]||checkpoint[95:80]!==16'h9000)$fatal(1,"NMI wake");
        tick(0,0,0,0);tick(0,0,0,0);stop_snapshot=checkpoint;
        if(!checkpoint[122]||checkpoint[121]||checkpoint[95:80]!==16'h8104)$fatal(1,"STP state");
        repeat(3)begin tick(1,1,0,0);if(checkpoint!==stop_snapshot||bus_valid)$fatal(1,"STP hold");end
        restore(wait_snapshot);tick(0,0,0,0);if(checkpoint!==wait_snapshot)$fatal(1,"wait restore");
        restore(stop_snapshot);tick(1,1,0,0);if(checkpoint!==stop_snapshot)$fatal(1,"stop restore");
        reset=1;repeat(2)@(negedge clk);reset=0;bus_ready=1;repeat(2)@(negedge clk);bus_ready=0;
        if(checkpoint[122:121]!=0||checkpoint[95:80]!==16'h8000||!idle)$fatal(1,"reset did not clear stop");
        restore({7'b0,1'b0,8'h04,8'h00,8'h00,16'h8200,16'b0,16'h01ff,16'b0,16'b0,16'b0});
        tick(0,0,0,0);if(checkpoint[95:80]!==16'h8202||checkpoint[119:112]!==4)$fatal(1,"WDM reserved signature");
        $display("PASS native/E block move forward/backward and 8-bit wrap, checkpoint and NMI between bytes, %0d move writes, WAI/STP state restore/wake/reset, WDM slot",moves);
        $finish;
    end
endmodule
