// A locally authored program executes from real simulated byte memory.
module program_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,saved,final_state;
    logic [7:0] mem[0:196607];
    integer i,pass,cycle=0,writes=0;
    cpu816 dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<196608?mem[bus_addr]:8'hff;
    always @(posedge clk) if(!reset&&bus_valid&&bus_ready&&bus_write) begin
        if(bus_addr>=196608)$fatal(1,"outside test RAM");
        mem[bus_addr]<=bus_wdata;
        writes<=writes+1;
    end
    task automatic instruction;
        integer elapsed;
        begin
            if(!idle||fault)$fatal(1,"instruction start");
            step=1; bus_ready=0; @(negedge clk);step=0;elapsed=0;
            while(!done) begin
                bus_ready=((cycle+pass*3)%4)!=0;
                cycle=cycle+1;elapsed=elapsed+1;
                @(negedge clk);
                if(elapsed>50)$fatal(1,"instruction watchdog");
            end
            bus_ready=0;
            if(!idle||fault)$fatal(1,"instruction result");
        end
    endtask
    initial begin
        // Reset vector, emulation-to-native transition, 16-bit loop and
        // banked jump, then 8-bit long store from bank 1 to bank 2.
        mem['hfffc]=0;mem['hfffd]=8'h80;
        mem['h8000]=8'h18;mem['h8001]=8'hfb;
        mem['h8002]=8'hc2;mem['h8003]=8'h30;
        mem['h8004]=8'ha9;mem['h8005]=8'h34;mem['h8006]=8'h12;
        mem['h8007]=8'h8d;mem['h8008]=0;mem['h8009]=8'h20;
        mem['h800a]=8'ha2;mem['h800b]=3;mem['h800c]=0;
        mem['h800d]=8'had;mem['h800e]=0;mem['h800f]=8'h20;
        mem['h8010]=8'h18;
        mem['h8011]=8'h69;mem['h8012]=1;mem['h8013]=0;
        mem['h8014]=8'h8d;mem['h8015]=0;mem['h8016]=8'h20;
        mem['h8017]=8'hca;mem['h8018]=8'hd0;mem['h8019]=8'hf3;
        mem['h801a]=8'h5c;mem['h801b]=0;mem['h801c]=8'h90;mem['h801d]=1;
        mem['h19000]=8'he2;mem['h19001]=8'h20;
        mem['h19002]=8'ha9;mem['h19003]=8'h80;
        mem['h19004]=8'h8f;mem['h19005]=0;mem['h19006]=8'h25;mem['h19007]=2;
        mem['h19008]=8'hea;mem['h22500]=0;
        repeat(2)@(negedge clk);reset=0;bus_ready=1;
        repeat(2)@(negedge clk);bus_ready=0;
        pass=0;
        repeat(6)instruction();
        saved=checkpoint;
        if(checkpoint[95:80]!==16'h800d||{mem['h2001],mem['h2000]}!==16'h1234||checkpoint[31:16]!==16'h0003)
            $fatal(1,"unexpected initial loop state");
        for(pass=0;pass<2;pass=pass+1)begin
            if(pass==1) begin
                // Explicitly restore the touched bytes and CPU checkpoint.
                // Automatic memory undo is a separate future integration.
                mem['h2000]=8'h34;mem['h2001]=8'h12;mem['h22500]=0;
                restore_state=saved;restore_valid=1;@(negedge clk);restore_valid=0;
                if(!restore_accepted||checkpoint!==saved)$fatal(1,"restore loop");
            end
            repeat(23)instruction();
            if({mem['h2001],mem['h2000]}!==16'h1237||mem['h22500]!==8'h80||
               checkpoint[15:0]!==16'h1280||checkpoint[31:16]!==0||
               checkpoint[111:104]!==8'h01||checkpoint[95:80]!==16'h9009)
                $fatal(1,"program mismatch %h RAM %h %h %h",checkpoint,mem['h2001],mem['h2000],mem['h22500]);
            if(pass==0)final_state=checkpoint;
            else if(checkpoint!==final_state)$fatal(1,"replay diverged");
        end
        if(writes!=16)$fatal(1,"unexpected write count %0d",writes);
        $display("PASS original program: native 16-bit loop and banked 8-bit store; 23 instructions replayed; %0d committed byte writes; final state %h",writes,checkpoint);
        $finish;
    end
endmodule
