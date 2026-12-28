module dma_tb;
    logic clk=0;always #5 clk=!clk;
    logic reset=1,mm_valid=0,mm_write=1,frame_open=1,cpu_idle=0;
    logic [23:0] mm_address=0;
    logic [7:0] mm_wdata=0,free_pages=32;
    wire mm_selected,mm_ready,mm_rejected,block_cpu,bus_owner,done,fault,master_tick,bus_valid,bus_write,restore_accepted;
    wire [7:0] mm_rdata,bus_wdata;
    wire [23:0] bus_address;
    logic bus_ready=0,bus_rejected=0;
    wire [7:0] bus_rdata=bus_address[7:0]^8'h5a;
    logic restore_valid=0;
    logic [455:0] restore_state=0;
    wire [455:0] checkpoint;
    snes_bidirectional_dma dut(.*);
    integer cycles=0,ticks=0,read_count=0,write_count=0,mode,byte_no,expected_a,expected_b,waits,refusals=0;
    logic [23:0] read_addr[0:1023],write_addr[0:1023];
    logic [7:0] written[0:1023];
    logic [455:0] saved;
    always @(posedge clk)if(!reset)begin
        cycles<=cycles+1;if(master_tick)ticks<=ticks+1;
        if(bus_valid&&bus_ready&&!bus_rejected)begin
            if(bus_write)begin write_addr[write_count]<=bus_address;written[write_count]<=bus_wdata;write_count<=write_count+1;end
            else begin read_addr[read_count]<=bus_address;read_count<=read_count+1;end
        end
        if(bus_owner&&mm_ready)$fatal(1,"simultaneous ownership");
    end
    task tick;begin @(posedge clk);#1;end endtask
    task put(input [15:0] addr,input [7:0] value,input bit refuse);
      begin @(negedge clk);mm_valid=1;mm_address={8'h80,addr};mm_wdata=value;#1;
        if(!mm_selected||mm_ready==refuse||mm_rejected!=refuse)$fatal(1,"config/trigger %h value=%h reject=%b expected=%b",addr,value,mm_rejected,refuse);
        if(refuse)begin saved=checkpoint;refusals=refusals+1;end
        tick();if(refuse&&saved!==checkpoint)$fatal(1,"refusal mutated descriptor");
        @(negedge clk);mm_valid=0;
      end
    endtask
    task configure(input integer ch,input [7:0] control,input [7:0] b,input [23:0] a,input [15:0] count);
      begin
        put(16'h4300+ch*16,control,0);put(16'h4301+ch*16,b,0);put(16'h4302+ch*16,a[7:0],0);
        put(16'h4303+ch*16,a[15:8],0);put(16'h4304+ch*16,a[23:16],0);
        put(16'h4305+ch*16,count[7:0],0);put(16'h4306+ch*16,count[15:8],0);
      end
    endtask
    task run;
      begin
        repeat(3)begin tick();if(bus_owner||bus_valid||!block_cpu)$fatal(1,"early bus takeover");end
        @(negedge clk);cpu_idle=1;waits=0;
        while(!done)begin
            bus_ready=(cycles%5)==0;tick();@(negedge clk);waits=waits+1;if(waits>10000||fault)$fatal(1,"DMA timeout");
        end
        cpu_idle=0;bus_ready=0;
      end
    endtask
    integer prior_rd,prior_wr,prior_ticks;
    initial begin
        repeat(2)tick();@(negedge clk);reset=0;
        for(mode=0;mode<8;mode=mode+1)begin
            // Modes reaching four B offsets use VMAIN/VMADD/VMDATAL ($15-$18).
            configure(0,mode,8'h15,24'h7e00fe,8);
            prior_rd=read_count;prior_wr=write_count;prior_ticks=ticks;
            put('h420b,1,0);run();
            if(read_count-prior_rd!=8||write_count-prior_wr!=8||ticks-prior_ticks!=80)$fatal(1,"mode counts");
            for(byte_no=0;byte_no<8;byte_no=byte_no+1)begin
                case(mode)
                0,2,6:expected_b=0;
                1,5:expected_b=byte_no%2;
                3,7:expected_b=(byte_no%4)/2;
                4:expected_b=byte_no%4;
                endcase
                expected_a=24'h7e00fe+byte_no;
                if(read_addr[prior_rd+byte_no]!==expected_a||
                    write_addr[prior_wr+byte_no]!==24'h002115+expected_b||
                    written[prior_wr+byte_no]!==(8'(expected_a)^8'h5a))$fatal(1,"DMA pattern/data");
            end
        end
        // Channel order, decrement wrap and fixed source.
        configure(7,'h08,'h22,'h7f1234,2);configure(1,'h10,'h18,'h7e0000,3);
        prior_rd=read_count;prior_wr=write_count;prior_ticks=ticks;
        put('h420b,'h82,0);run();
        if(ticks-prior_ticks!=64||read_addr[prior_rd]!==24'h7e0000||read_addr[prior_rd+1]!==24'h7effff||
            read_addr[prior_rd+2]!==24'h7efffe||read_addr[prior_rd+3]!==24'h7f1234||read_addr[prior_rd+4]!==24'h7f1234)
            $fatal(1,"channel order/address");
        configure(0,'h80,'h22,'h7e0000,1);put('h420b,1,1);
        configure(0,0,'h22,'h7e0000,0);put('h420b,1,1);
        configure(0,0,'h22,'h008000,5);free_pages=4;put('h420b,1,1);free_pages=32;
        configure(0,4,'h22,'h008000,4);put('h420b,1,1);
        configure(0,0,'h18,'h00ffff,2);put('h420b,1,1);
        configure(0,'h81,'h39,'h008000,2);put('h420b,1,1); // ROM destination
        configure(0,'h81,'h3b,'h7e0000,2);put('h420b,1,1); // read port overrun
        configure(0,'h81,'h39,'h7effff,2);prior_rd=read_count;prior_wr=write_count;prior_ticks=ticks;
        put('h420b,1,0);run();
        if(read_addr[prior_rd]!==24'h002139||read_addr[prior_rd+1]!==24'h00213a||
            write_addr[prior_wr]!==24'h7effff||write_addr[prior_wr+1]!==24'h7e0000||
            written[prior_wr]!==8'h63||written[prior_wr+1]!==8'h60||ticks-prior_ticks!=32)$fatal(1,"reverse pattern/wrap");
        frame_open=0;configure(0,0,'h18,'h008000,1);put('h420b,1,1);
        $display("DMA modes=8 accepted reads=%0d writes=%0d virtual ticks=%0d refusals=%0d",read_count,write_count,ticks,refusals);
        $finish;
    end
endmodule
