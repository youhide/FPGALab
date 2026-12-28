module ports_tb;
    logic clk=0;always #5 clk=!clk;
    logic reset=1,valid=0,write=1,vblank=0,vram_ready=1,cgram_ready=1,restore_valid=0;
    logic [23:0] address=0;
    logic [7:0] wdata=0;
    logic [47:0] restore_state=0;
    wire selected,ready,rejected,vram_valid,cgram_valid,forced_blank,restore_accepted;
    wire [14:0] vram_word,cgram_wdata;
    wire [1:0] vram_lanes;
    wire [15:0] vram_wdata;
    wire [7:0] cgram_address;
    wire [3:0] brightness;
    wire [47:0] checkpoint;
    snes_ppu_ports dut(.*);
    integer mode,a,mapped,checks=0,accepts=0;
    logic [47:0] saved;
    task tick;begin @(posedge clk);#1;end endtask
    task put(input [15:0] addr,input [7:0] d);
      begin @(negedge clk);valid=1;address={8'h80,addr};wdata=d;#1;
        if(!selected||!ready||rejected)$fatal(1,"write rejected %h",addr);
        tick();accepts=accepts+1;@(negedge clk);valid=0;end
    endtask
    initial begin
        repeat(2)tick();@(negedge clk);reset=0;
        // Independent arithmetic remap oracle for each 16-bit address.
        for(mode=0;mode<4;mode=mode+1)for(a=0;a<65536;a=a+1)begin
            @(negedge clk);restore_valid=1;
            restore_state={5'b0,1'b1,4'd15,1'b1,mode[1:0],2'b00,a[15:0],8'b0,1'b0,8'b0};
            #1;if(!restore_accepted)$fatal(1,"restore");
            tick();@(negedge clk);restore_valid=0;
            if(mode==0)mapped=a;
            else begin
                // Rotate the low (mode+7)-bit group left three.
                mapped=(a/ (1<<(mode+7)))*(1<<(mode+7))+
                    ((a%(1<<(mode+7)))*8)%(1<<(mode+7))+
                    ((a%(1<<(mode+7)))/(1<<(mode+4)));
            end
            if(vram_word!==mapped[14:0])$fatal(1,"remap %0d addr %h got %h expect %h",mode,a,vram_word,mapped);
            checks=checks+1;
        end
        // All increment variants and low/high selection, including wrap.
        for(mode=0;mode<4;mode=mode+1)begin
            put('h2115,mode);put('h2116,'hff);put('h2117,'hff);
            put('h2119,'h12);if(checkpoint[32:17]!==16'hffff)$fatal(1,"high increment selected");
            put('h2118,'h34);
            if(checkpoint[32:17]!==16'(16'hffff+(mode==0?1:mode==1?32:128)))$fatal(1,"low increment wrong");
            put('h2115,8'h80|mode);put('h2116,'hff);put('h2117,'hff);put('h2118,'h56);
            if(checkpoint[32:17]!==16'hffff)$fatal(1,"low increment selected");
            put('h2119,'h78);
            if(checkpoint[32:17]!==16'(16'hffff+(mode==0?1:mode==1?32:128)))$fatal(1,"high increment wrong");
        end
        put('h2121,'hff);put('h2122,'h34);saved=checkpoint;
        @(negedge clk);address='h002122;wdata='hff;valid=1;cgram_ready=0;#1;
        repeat(8)begin
            if(!selected||ready||!cgram_valid||cgram_address!==8'hff||cgram_wdata!==15'h7f34)$fatal(1,"CG stalled high");
            tick();if(checkpoint!==saved)$fatal(1,"CG stalled mutation");
        end
        @(negedge clk);cgram_ready=1;tick();@(negedge clk);valid=0;
        if(checkpoint[16:9]!==0||checkpoint[8]!==0)$fatal(1,"CGRAM wrap");
        // Active display access refusal, versus vertical blank.
        put('h2100,'h0f);@(negedge clk);valid=1;address='h002118;saved=checkpoint;#1;
        if(!rejected||ready||vram_valid)$fatal(1,"active VRAM access");
        tick();if(checkpoint!==saved)$fatal(1,"active mutation");
        @(negedge clk);valid=0;vblank=1;put('h2118,'h77);
        @(negedge clk);valid=1;write=0;address='h002139;#1;
        if(!selected||ready||!rejected)$fatal(1,"unimplemented VRAM read accepted");
        $display("VRAM remap addresses=%0d direct accepted=%0d CGRAM high stall=8",checks,accepts);
        $finish;
    end
endmodule
