module ports_tb;
    logic clk=0,reset=1,valid=0,write=1,vblank=0,vram_ready=1,cgram_ready=1,restore_valid=0;always #5 clk=!clk;
    logic [23:0] address=0;
    logic [7:0] wdata=0;
    logic [79:0] restore_state=0;
    wire selected,ready,rejected,vram_valid,vram_write,cgram_valid,cgram_write,forced_blank,restore_accepted;
    wire [7:0] rdata,cgram_address;
    wire [14:0] vram_word,cgram_wdata;
    wire [1:0] vram_lanes;
    wire [15:0] vram_wdata;
    wire [3:0] brightness;
    wire [79:0] checkpoint;
    wire [15:0] vram_rdata=vram_word==0?16'h1234:vram_word==1?16'h5678:16'h9abc;
    wire [14:0] cgram_rdata=cgram_address==255?15'h7fd5:15'h3412;
    snes_ppu_readback dut(.*);
    logic [79:0] saved;
    integer checks=0;
    task tick;begin @(posedge clk);#1;end endtask
    task put(input [15:0] a,input [7:0] v);
      begin @(negedge clk);address={8'h80,a};wdata=v;valid=1;write=1;#1;
        if(!selected||!ready||rejected)$fatal(1,"write %h",a);tick();@(negedge clk);valid=0;end
    endtask
    task get(input [15:0] a,input [7:0] expected,input integer stall);
      begin @(negedge clk);address={8'h80,a};valid=1;write=0;vram_ready=0;cgram_ready=0;#1;saved=checkpoint;
        repeat(stall)begin
            if(!selected||ready||rejected||(!vram_valid&&!cgram_valid))$fatal(1,"read stall %h",a);
            tick();if(checkpoint!==saved)$fatal(1,"stall mutation");
        end
        @(negedge clk);vram_ready=1;cgram_ready=1;#1;
        if(!ready||rejected||rdata!==expected)$fatal(1,"read %h got %h exp %h",a,rdata,expected);
        tick();@(negedge clk);valid=0;checks=checks+1;
      end
    endtask
    initial begin
        repeat(2)tick();@(negedge clk);reset=0;
        put('h2115,'h80);put('h2116,0);put('h2117,0);
        get('h2139,'h34,0);get('h213a,'h12,6);
        get('h2139,'h34,0);get('h213a,'h12,3);
        get('h2139,'h78,0);
        restore_state=checkpoint;
        get('h213a,'h56,4);get('h2139,'hbc,0);get('h213a,'h9a,2);
        @(negedge clk);restore_valid=1;#1;if(!restore_accepted)$fatal(1,"restore");tick();@(negedge clk);restore_valid=0;
        get('h213a,'h56,3);get('h2139,'hbc,0);get('h213a,'h9a,3);
        put('h2121,'hff);get('h213b,'hd5,5);get('h213b,'hff,5);get('h213b,'h12,2);get('h213b,'h34,2);
        put('h2100,'h0f);@(negedge clk);valid=1;write=0;address='h002139;#1;
        if(!rejected||ready||vram_valid)$fatal(1,"active access");saved=checkpoint;tick();if(saved!==checkpoint)$fatal(1,"refusal mutation");
        $display("buffered PPU direct reads=%0d stalled/restore/active refusal checked",checks);$finish;
    end
endmodule
