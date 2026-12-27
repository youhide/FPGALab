module network_tb;
    logic clk=0,system_reset=1,valid=0;
    logic [1:0] op=0,p1=0,p2=0,correction_input=0;
    logic [31:0] correction_frame=0,confirmed_next=0;
    logic correction_player=0;
    wire boot_ready,host_ready,done,rejected,fault,publish;
    wire [159:0] published_regs;
    wire [31:0] memory_frame,retained_floor;
    wire [3:0] allocated_pages;
    console816 dut(.*);
    always #5 clk=~clk;
    logic [7:0] cmd;
    integer rc,elapsed,i,operation,a,b,target,player,input_value,floor;
    logic [159:0] before_state;
    initial begin
        repeat(2)@(negedge clk);system_reset=0;
        wait(host_ready);@(negedge clk);
        $display("READY");$fflush();
        forever begin
            rc=$fscanf(32'h80000000,"%s",cmd);
            if(rc!=1||cmd=="Q")$finish;
            else if(cmd=="C")begin
                rc=$fscanf(32'h80000000,"%d %d %d %d %d %d %d",
                    operation,a,b,target,player,input_value,floor);
                if(rc!=7)$fatal(1,"bad command");
                elapsed=0;
                while(!host_ready)begin @(negedge clk);elapsed=elapsed+1;if(elapsed>50000)$fatal(1,"host ready timeout");end
                before_state=published_regs;
                op=2'(operation);p1=2'(a);p2=2'(b);correction_frame=32'(target);
                correction_player=1'(player);correction_input=2'(input_value);confirmed_next=32'(floor);
                valid=1;@(negedge clk);valid=0;
                while(!done)begin
                    if(publish||published_regs!==before_state||fault)$fatal(1,"speculative state changed or fault");
                    @(negedge clk);elapsed=elapsed+1;if(elapsed>50000)$fatal(1,"command timeout");
                end
                if(fault||rejected||!publish||memory_frame!==published_regs[31:0])
                    $fatal(1,"command rejected or missing publication");
                $display("OK %040h %0d %0d",published_regs,memory_frame,allocated_pages);$fflush();
            end else if(cmd=="D")begin
                $write("STATE %040h %0d",published_regs,memory_frame);
                for(i=0;i<4096;i=i+1)$write(" %08h",dut.mem.ram[i]);
                $display("");$fflush();
            end else $fatal(1,"bad command");
        end
    end
endmodule
