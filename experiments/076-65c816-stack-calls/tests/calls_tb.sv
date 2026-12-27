module calls_tb;
    logic clk=0,reset=1,step=0,idle,done,fault,bus_valid,bus_write,bus_ready=0;
    logic restore_valid=0,restore_accepted;
    logic [23:0] bus_addr;
    logic [7:0] bus_wdata,bus_rdata;
    logic [127:0] restore_state=0,checkpoint,saved,final_state;
    logic [7:0] mem[0:131071];
    integer pass,cycle=0,writes=0,i;
    cpu816 dut(.*);
    always #5 clk=~clk;
    assign bus_rdata=bus_addr<131072?mem[bus_addr]:8'hff;
    always @(posedge clk) if(!reset&&bus_valid&&bus_ready&&bus_write) begin
        if(bus_addr>=131072)$fatal(1,"outside RAM");
        mem[bus_addr]<=bus_wdata;writes<=writes+1;
    end
    task automatic instruction;
        integer elapsed;
        begin
            if(!idle||fault)$fatal(1,"invalid instruction start");
            step=1;bus_ready=0;@(negedge clk);step=0;elapsed=0;
            while(!done)begin
                bus_ready=((cycle+pass*3)%4)!=0;
                cycle=cycle+1;elapsed=elapsed+1;
                @(negedge clk);
                if(elapsed>64)$fatal(1,"instruction timeout");
            end
            bus_ready=0;
            if(!idle||fault)$fatal(1,"instruction trap");
        end
    endtask
    initial begin
        #1000000;$fatal(1,"watchdog");
    end
    initial begin
        // Original banked program:
        // enter native, initialize A/X/Y, JSR; save all registers,
        // JSL to bank 1, clobber registers/flags, RTL, restore and RTS.
        mem['hfffc]=0;mem['hfffd]=8'h80;
        mem['h8000]=8'h18;mem['h8001]=8'hfb;
        mem['h8002]=8'hc2;mem['h8003]=8'h30;
        mem['h8004]=8'ha9;mem['h8005]=8'h34;mem['h8006]=8'h12;
        mem['h8007]=8'ha2;mem['h8008]=8'hab;mem['h8009]=0;
        mem['h800a]=8'ha0;mem['h800b]=8'h67;mem['h800c]=8'h45;
        mem['h800d]=8'h20;mem['h800e]=0;mem['h800f]=8'h81;
        mem['h8010]=8'hea;
        mem['h8100]=8'h48;mem['h8101]=8'hda;mem['h8102]=8'h5a;mem['h8103]=8'h08;
        mem['h8104]=8'h22;mem['h8105]=0;mem['h8106]=8'h90;mem['h8107]=1;
        mem['h8108]=8'h28;mem['h8109]=8'h7a;mem['h810a]=8'hfa;mem['h810b]=8'h68;mem['h810c]=8'h60;
        mem['h19000]=8'ha9;mem['h19001]=8'hef;mem['h19002]=8'hbe;
        mem['h19003]=8'ha2;mem['h19004]=8'hfe;mem['h19005]=8'hca;
        mem['h19006]=8'ha0;mem['h19007]=8'hff;mem['h19008]=8'hff;
        mem['h19009]=8'h18;mem['h1900a]=8'h6b;
        mem['h8200]=8'h48;mem['h8201]=8'h68;
        for(i='h1f0;i<='h1ff;i=i+1)mem[i]=8'hcc;
        repeat(2)@(negedge clk);reset=0;bus_ready=1;
        repeat(2)@(negedge clk);bus_ready=0;pass=0;
        repeat(6)instruction();
        saved=checkpoint;
        if(checkpoint[95:80]!==16'h800d||checkpoint[119:112]!==8'h05||
            checkpoint[63:48]!==16'h01ff)$fatal(1,"boot setup %h",checkpoint);
        for(pass=0;pass<2;pass=pass+1)begin
            if(pass==1)begin
                for(i='h1f0;i<='h1ff;i=i+1)mem[i]=8'hcc;
                restore_state=saved;restore_valid=1;@(negedge clk);restore_valid=0;
                if(!restore_accepted||checkpoint!==saved)$fatal(1,"restore failed");
            end
            repeat(6)instruction(); // JSR, 4 pushes, JSL
            if(checkpoint[111:104]!==1||checkpoint[95:80]!==16'h9000||
                checkpoint[63:48]!==16'h01f3)$fatal(1,"nested call state %h",checkpoint);
            if({mem['h1ff],mem['h1fe],mem['h1fd],mem['h1fc],mem['h1fb],mem['h1fa],
                mem['h1f9],mem['h1f8],mem['h1f7],mem['h1f6],mem['h1f5],mem['h1f4]}
                !==96'h800f123400ab456705008107)$fatal(1,"stack contents");
            repeat(11)instruction();
            if(checkpoint[111:104]!==0||checkpoint[95:80]!==16'h8011||
                checkpoint[63:48]!==16'h01ff||checkpoint[47:0]!==48'h456700ab1234||
                checkpoint[119:112]!==8'h05)$fatal(1,"nested return %h",checkpoint);
            if(pass==0)final_state=checkpoint;
            else if(checkpoint!==final_state)$fatal(1,"nested replay diverged");
        end
        // Exact emulation stack wrap and high-accumulator-byte preservation.
        restore_state={7'b0,1'b1,8'h34,8'b0,8'b0,16'h8200,16'b0,16'h0100,16'b0,16'b0,16'hca11};
        restore_valid=1;@(negedge clk);restore_valid=0;
        if(!restore_accepted)$fatal(1,"emulation restore");
        instruction();
        if(checkpoint[63:48]!==16'h01ff||mem['h100]!==8'h11)$fatal(1,"emulation push wrap");
        instruction();
        if(checkpoint[63:48]!==16'h0100||checkpoint[15:0]!==16'hca11)$fatal(1,"emulation pull wrap");
        if(writes!=25)$fatal(1,"write count %0d",writes);
        $display("PASS nested native JSR/JSL/RTL/RTS, 17-instruction suffix replay, exact 12 stack bytes; emulation page wrap, %0d committed writes",writes);
        $finish;
    end
endmodule
