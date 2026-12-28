module tb;
    logic clk=0,clock_enable=0; initial begin wait(clock_enable);forever #5 clk=!clk;end
    logic reset=1,step=0;
    wire idle,done,fault,cv,cw;
    wire [23:0] ca;
    wire [7:0] cd,rd;
    wire [127:0] cp;
    logic cpu_restore=0;
    logic [127:0] cpu_saved;
    wire cpu_restored;
    logic [7:0] initial_ram[0:131071], final_ram[0:131071];
    logic [127:0] final_cp;
    logic [24:0] initial_port,final_port;
    wire cr,reject;
    logic cpu_mode=0,v=0,w=0;
    logic [23:0] a=0;
    logic [7:0] data=0;
    wire valid=cpu_mode?cv:v;
    wire write=cpu_mode?cw:w;
    wire [23:0] address=cpu_mode?ca:a;
    wire [7:0] wdata=cpu_mode?cd:data;
    logic ram_ready=0,rom_ready=0;
    wire rv,rw,ov;
    wire [16:0] ra;
    wire [21:0] oa;
    wire [7:0] wd;
    logic [7:0] ram[0:131071];
    logic [7:0] rom[0:32767];
    logic restore=0;
    logic [24:0] restored=0;
    wire accepted;
    wire [24:0] state;
    logic [23:0] probe_address=0;
    wire [2:0] target;
    wire [21:0] offset;
    snes_aperture map(probe_address,target,offset);
    snes_bus bus(clk,reset,valid,write,address,wdata,cr,reject,rd,
        rv,rw,ra,wd,ram_ready,ram[ra],ov,oa,rom_ready,rom[oa[14:0]],
        restore,restored,accepted,state);
    cpu816_interrupt cpu(clk,reset,step,idle,done,fault,cv,cw,ca,cd,
        cr&&cpu_mode,rd,cpu_restore,cpu_saved,cpu_restored,cp,1'b0,1'b0,);
    integer writes=0,accepted_bytes=0;
    always @(posedge clk) if(!reset) begin
        if(rv&&ram_ready&&rw) begin ram[ra]<=wd; writes<=writes+1; end
        if(valid&&cr) accepted_bytes<=accepted_bytes+1;
        if((rv&&ov)||(reject&&cr)) $fatal(1,"invalid one-hot/ack");
    end
    integer b,p,k;
    integer counts[0:3];
    integer idx;
    reg [2:0] expected_target;
    reg [21:0] expected_offset;
    reg [24:0] saved;
    task tick; begin @(posedge clk); #1; end endtask
    task transact(input bit wr,input [23:0] addr,input [7:0] val,input [7:0] expect_read,input integer delay_cycles);
        reg [24:0] before_state;
        begin
            @(negedge clk); v=1; w=wr; a=addr; data=val; ram_ready=0;rom_ready=0;
            #1; before_state=state;
            repeat(delay_cycles) begin
                if(cr||reject) $fatal(1,"unexpected acknowledge/refusal during stall %h",addr);
                tick(); if(state!==before_state) $fatal(1,"stall mutated state");
            end
            @(negedge clk);ram_ready=1;rom_ready=1; #1;
            if(!cr||reject||(!wr&&rd!==expect_read)) $fatal(1,"transaction %h rd=%h expected=%h",addr,rd,expect_read);
            tick();
            @(negedge clk);v=0;ram_ready=0;rom_ready=0;
        end
    endtask
    task refused(input bit wr,input [23:0] addr);
        begin
            @(negedge clk);v=1;w=wr;a=addr;data=8'h99;ram_ready=1;rom_ready=1;#1;
            saved=state;
            repeat(4) begin
                if(!reject||cr||rv||ov) $fatal(1,"missing fail-closed %h",addr);
                tick(); if(state!==saved) $fatal(1,"refusal changed state");
            end
            @(negedge clk);v=0;ram_ready=0;rom_ready=0;
        end
    endtask
    task emit(input [7:0] byte_value);begin rom[idx]=byte_value;idx=idx+1;end endtask
    task lda(input [7:0] x);begin emit('ha9);emit(x);end endtask
    task sta(input [15:0] x);begin emit('h8d);emit(x[7:0]);emit(x[15:8]);end endtask
    task longload(input [23:0] x);begin emit('haf);emit(x[7:0]);emit(x[15:8]);emit(x[23:16]);end endtask
    task longstore(input [23:0] x);begin emit('h8f);emit(x[7:0]);emit(x[15:8]);emit(x[23:16]);end endtask
    integer instructions=0,timeout,run_index;
    task execute_program;
      begin
        while(!cp[122]) begin
            @(negedge clk);step=1;tick();@(negedge clk);step=0;
            timeout=0;
            while(!done) begin tick();timeout=timeout+1;if(timeout>100) $fatal(1,"instruction timeout addr=%h",ca);end
            if(fault||reject) $fatal(1,"CPU failed addr=%h state=%h",ca,cp);
            instructions=instructions+1;
            if(instructions>100) $fatal(1,"missing STP");
        end
      end
    endtask
    initial begin
        for(k=0;k<131072;k=k+1) ram[k]=0;
        for(k=0;k<32768;k=k+1) rom[k]=8'hea;
        for(k=0;k<4;k=k+1) counts[k]=0;
        // Independent range model: all 16 MiB byte addresses.
        if(!$test$plusargs("skip_map")) for(b=0;b<256;b=b+1) for(p=0;p<65536;p=p+1) begin
            probe_address=b*65536+p;
            expected_target=0; expected_offset=0;
            if(b==126||b==127) begin expected_target=1;expected_offset=(b-126)*65536+p;end
            else if((b<64||(b>=128&&b<192))&&p<8192) begin expected_target=1;expected_offset=p;end
            else if((b<64||(b>=128&&b<192))&&p>=8576&&p<8580) begin expected_target=3;expected_offset=p-8576;end
            else if(p>=32768) begin expected_target=2;expected_offset=(b%128)*32768+p-32768;end
            #1;
            if(target!==expected_target||offset!==expected_offset) $fatal(1,"decode %h got %d/%h expected %d/%h",probe_address,target,offset,expected_target,expected_offset);
            counts[target]=counts[target]+1;
        end
        $display("decode bytes unsupported=%0d wram=%0d rom=%0d wmport=%0d",counts[0],counts[1],counts[2],counts[3]);
        if($test$plusargs("map_only")) $finish;
        clock_enable=1;
        // Manual aperture tests before CPU holds the bus.
        @(negedge clk);reset=0;
        transact(1,24'h7e1234,8'h55,0,4);
        transact(0,24'hbf1234,0,8'h55,3);
        transact(1,24'h002181,8'hff,0,0);
        transact(1,24'h802182,8'hff,0,0);
        transact(1,24'h3f2183,8'hff,0,0);
        transact(1,24'hbf2180,8'h9b,0,5);
        if(state[24:8]!==0||ram[131071]!==8'h9b) $fatal(1,"port wrap");
        transact(1,24'h002180,8'h63,0,8);
        if(state[24:8]!==1||ram[0]!==8'h63) $fatal(1,"port next");
        // Restore pointer and last accepted bus byte only at idle.
        @(negedge clk);restore=1;restored={17'h1ffff,8'h44};#1;
        if(!accepted) $fatal(1,"idle restore refused");tick();
        @(negedge clk);restore=0;
        transact(0,24'h802180,0,8'h9b,4);
        transact(0,24'h002180,0,8'h63,4);
        refused(0,24'h002182);refused(1,24'h008000);refused(0,24'h002100);refused(1,24'h706000);
        @(negedge clk);v=1;w=0;a=24'h7e0000;restore=1;ram_ready=0;#1;
        if(accepted) $fatal(1,"active restore accepted");
        tick();@(negedge clk);v=0;restore=0;
        // Original lab program from the reset vector in a bank-00 ROM aperture.
        // Configure WMDATA, cross the 128KiB wrap, read direct aliases,
        // write second-bank WRAM and read through its physical aperture.
        idx=0;lda('hff);sta('h2181);sta('h2182);lda(1);sta('h2183);
        lda('ha6);sta('h2180);lda('h72);sta('h2180);
        longload('h7fffff);sta('h0010);
        longload('h800000);sta('h0011);
        lda('hbc);longstore('h7f1234);longload('h7f1234);sta('h0012);
        emit('hdb); // STP
        rom[32764]=0;rom[32765]=8'h80;
        @(negedge clk);reset=1;cpu_mode=1;ram_ready=1;rom_ready=1;tick();
        @(negedge clk);reset=0;
        timeout=0;while(!idle) begin tick();timeout=timeout+1;if(timeout>100) $fatal(1,"reset timeout");end
        cpu_saved=cp;initial_port=state;
        for(k=0;k<131072;k=k+1) initial_ram[k]=ram[k];
        execute_program();
        final_cp=cp;final_port=state;
        for(k=0;k<131072;k=k+1) final_ram[k]=ram[k];
        // Restore all mutable participants at an instruction boundary.
        // The complete RAM image is owned by this test, not the RTL bus.
        @(negedge clk);cpu_restore=1;restore=1;restored=initial_port;
        for(k=0;k<131072;k=k+1) ram[k]=initial_ram[k];
        #1;if(!accepted) $fatal(1,"coordinated port restore refused");
        tick();if(!cpu_restored||cp!==cpu_saved||state!==initial_port) $fatal(1,"coordinated restore failed");
        @(negedge clk);cpu_restore=0;restore=0;
        execute_program();
        if(cp!==final_cp||state!==final_port) $fatal(1,"coordinated replay registers");
        for(k=0;k<131072;k=k+1) if(ram[k]!==final_ram[k]) $fatal(1,"replay RAM %h",k);
        $display("coordinated replay matched all 131072 RAM bytes, CPU checkpoint and port pointer/MDR");
        if(ram[131071]!==8'ha6||ram[0]!==8'h72||ram[16]!==8'ha6||ram[17]!==8'h72||ram[18]!==8'hbc||ram[17'h11234]!==8'hbc)
            $fatal(1,"CPU memory result");
        $display("CPU instructions=%0d state=%h bus=%h accepted=%0d RAM writes=%0d",instructions,cp,state,accepted_bytes,writes);
        $finish;
    end
endmodule
