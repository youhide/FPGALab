module bg_tb;
    logic clk=0,reset=1,valid=0,write=1;always #5 clk=!clk;
    logic [23:0] address=0;
    logic [7:0] wdata=0;
    wire selected,ready,rejected,enabled;
    wire [14:0] map_base,tile_base;
    wire [9:0] scroll_x,scroll_y;
    logic restore_valid=0;
    logic [51:0] restore_state=0;
    wire restore_accepted;
    wire [51:0] checkpoint;
    snes_bg1_regs dut(.*);
    integer i,xx=0,yy=0,prev=0,checks=0;
    logic [51:0] saved;
    task tick;begin @(posedge clk);#1;end endtask
    task put(input [15:0] addr,input [7:0] data,input bit refuse);
      begin @(negedge clk);valid=1;address={8'h80,addr};wdata=data;#1;saved=checkpoint;
        if(!selected||ready==refuse||rejected!=refuse)$fatal(1,"BG register %h",addr);
        tick();if(refuse&&checkpoint!==saved)$fatal(1,"refused change");
        @(negedge clk);valid=0;end
    endtask
    initial begin
        repeat(2)tick();@(negedge clk);reset=0;
        put('h2105,0,0);put('h2107,'hfc,0);put('h210b,'h0f,0);put('h212c,1,0);
        if(map_base!==15'h7c00||tile_base!==15'h7000||!enabled)$fatal(1,"base wrapping");
        for(i=0;i<1024;i=i+1)begin
            if(i%2==0)begin put('h210d,8'(i*37+13),0);xx=((i*37+13)&255)*256+(prev&248)+((xx/256)&7);end
            else begin put('h210e,8'(i*37+13),0);yy=((i*37+13)&255)*256+prev;end
            prev=(i*37+13)&255;
            if(scroll_x!==(xx&1023)||scroll_y!==(yy&1023))$fatal(1,"scroll latch %d",i);
            checks=checks+1;
        end
        @(negedge clk);restore_state=checkpoint;
        put('h2107,4,0);put('h210b,0,0);put('h212c,0,0);
        @(negedge clk);restore_valid=1;#1;if(!restore_accepted)$fatal(1,"restore");
        tick();if(checkpoint!==restore_state)$fatal(1,"restore mismatch");
        @(negedge clk);restore_valid=0;
        put('h2105,1,1);put('h2107,1,1);put('h210b,'h10,1);put('h212c,2,1);put('h2131,1,1);
        $display("BG1 scroll writes/compares=%0d invalid modes/layers refused=5",checks);$finish;
    end
endmodule
