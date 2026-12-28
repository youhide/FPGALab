module io_tb;
    logic clk=0;always #5 clk=!clk;
    logic reset=1,valid=0,write=0;
    logic [23:0] address=0;
    logic [7:0] wdata=0,mdr=8'h60;
    wire selected,ready,rejected,nmi_pending,irq_level;
    wire [7:0] rdata;
    logic vblank=0,hblank=0,dot_tick=0,nmi_accepted=0;
    logic [8:0] hcount=0,vcount=0;
    logic [11:0] pad1=12'hb35,pad2=12'h48a;
    logic restore_valid=0;
    logic [63:0] restore_state=0;
    wire restore_accepted;
    wire [63:0] checkpoint;
    snes_cpu_io dut(.*);
    integer transactions=0,serial_bits=0;
    logic [63:0] snapshot,after;
    logic [15:0] serial1,serial2;
    task tick;begin @(posedge clk);#1;end endtask
    task put(input [23:0] a,input [7:0] d);
      begin @(negedge clk);valid=1;write=1;address=a;wdata=d;#1;
        if(!selected||!ready||rejected) $fatal(1,"write %h",a);
        tick();transactions=transactions+1;
        @(negedge clk);valid=0;end
    endtask
    task get(input [23:0] a,input [7:0] expected);
      begin @(negedge clk);valid=1;write=0;address=a;#1;
        if(!selected||!ready||rejected||rdata!==expected) $fatal(1,"read %h %h!=%h",a,rdata,expected);
        tick();transactions=transactions+1;
        @(negedge clk);valid=0;end
    endtask
    task dot(input [8:0] h,input [8:0] v);
      begin @(negedge clk);hcount=h;vcount=v;dot_tick=1;tick();@(negedge clk);dot_tick=0;end
    endtask
    task restore;
      begin @(negedge clk);restore_valid=1;restore_state=snapshot;#1;
        if(!restore_accepted) $fatal(1,"restore rejected");
        tick();@(negedge clk);restore_valid=0;end
    endtask
    task refuse(input bit wr,input [23:0] a,input [7:0] d);
      begin @(negedge clk);valid=1;write=wr;address=a;wdata=d;#1;snapshot=checkpoint;
        if(!selected||ready||!rejected) $fatal(1,"refusal %h",a);
        tick();if(checkpoint!==snapshot) $fatal(1,"refused state");
        @(negedge clk);valid=0;end
    endtask
    integer i;
    initial begin
        repeat(2)tick();@(negedge clk);reset=0;
        // NMI set with disabled delivery; late enable produces pending edge.
        @(negedge clk);vblank=1;tick();if(nmi_pending) $fatal(1,"disabled NMI");
        put('h804200,'h80);if(!nmi_pending) $fatal(1,"late-enable NMI");
        get('h3f4210,'he2);if(!nmi_pending) $fatal(1,"read-clear lost queued edge");
        get('hbf4210,'h62);
        @(negedge clk);nmi_accepted=1;tick();@(negedge clk);nmi_accepted=0;
        if(nmi_pending) $fatal(1,"ack not cleared");
        @(negedge clk);vblank=0;tick();@(negedge clk);vblank=1;tick();
        if(!nmi_pending) $fatal(1,"next vblank");
        @(negedge clk);nmi_accepted=1;tick();@(negedge clk);nmi_accepted=0;
        hblank=1;get('h004212,'he0);vblank=0;hblank=0;tick();
        // All three modes, equality vs nonmatching coordinates.
        put('h004207,5);put('h004208,1);put('h004209,7);put('h00420a,0);
        put('h004200,'h10);dot(260,7);if(irq_level)$fatal(1,"early H IRQ");
        dot(261,42);if(!irq_level)$fatal(1,"H IRQ");
        get('h804211,'he0);if(irq_level)$fatal(1,"IRQ clear");
        put('h004200,'h20);dot(1,7);if(irq_level)$fatal(1,"early V IRQ");
        dot(0,7);if(!irq_level)$fatal(1,"V IRQ");
        get('h004211,'he0);
        put('h004200,'h30);dot(261,6);dot(260,7);if(irq_level)$fatal(1,"early HV IRQ");
        dot(261,7);if(!irq_level)$fatal(1,"HV IRQ");
        put('h004200,0);if(irq_level)$fatal(1,"IRQ disable");
        get('h004211,'h60);
        // Both pads latch independently, exact order, saturated one bits.
        put('h004016,1);get('h004016,'h61);get('h004017,'h7c);
        put('h804016,0);serial1={pad1,4'b0};serial2={pad2,4'b0};
        for(i=0;i<7;i=i+1) begin
            get('h004016,{7'b0110000,serial1[15-i]});get('h804017,{7'b0111110,serial2[15-i]});
            serial_bits=serial_bits+2;
        end
        snapshot=checkpoint;
        for(i=7;i<16;i=i+1) begin
            get('h004016,{7'b0110000,serial1[15-i]});get('h804017,{7'b0111110,serial2[15-i]});
            serial_bits=serial_bits+2;
        end
        get('h004016,'h61);get('h004017,'h7d);after=checkpoint;
        restore();
        // Live pad inputs changed: the in-flight serial snapshot is retained.
        pad1=0;pad2='hfff;
        for(i=7;i<16;i=i+1) begin
            get('h004016,{7'b0110000,serial1[15-i]});get('h804017,{7'b0111110,serial2[15-i]});
            serial_bits=serial_bits+2;
        end
        get('h004016,'h61);get('h004017,'h7d);
        if(checkpoint!==after)$fatal(1,"serial restore replay");
        refuse(1,'h004200,1);refuse(1,'h004211,0);refuse(0,'h004208,0);
        @(negedge clk);valid=1;address='h404016;#1;if(selected||ready||rejected)$fatal(1,"non-system bank selected");
        $display("CPU I/O direct accepted=%0d serial_bits=%0d state=%h",transactions,serial_bits,checkpoint);
        $finish;
    end
endmodule
