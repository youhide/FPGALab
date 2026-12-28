module owner_tb;
    logic clk=0;always #5 clk=!clk;
    logic system_reset=1,guest_valid=0,guest_write=0,guest_conflict=0,host_valid=0;
    wire boot_ready,guest_ready,fault,host_ready,host_done,host_rejected,frame_open;
    logic [15:0] guest_address=0,host_address=0;
    logic [3:0] guest_mask=0;
    logic [31:0] guest_data=0,host_target=0;
    logic [2:0] host_op=0;
    wire [31:0] guest_rdata,host_data,frame,retained_floor;
    wire [2:0] allocated_pages;
    snes_memory_owner #(.POOL_BITS(2)) dut(.*);
    integer i,waits,checks=0;
    logic [31:0] baseline[0:49279],expected[0:49279];
    task tick;begin @(posedge clk);#1;end endtask
    task admin(input [2:0] op,input [31:0] target,input [15:0] addr,input bit refused);
      begin @(negedge clk);if(!host_ready)$fatal(1,"host not ready");host_op=op;host_target=target;host_address=addr;host_valid=1;
        tick();@(negedge clk);host_valid=0;waits=0;
        while(!host_done)begin tick();waits=waits+1;if(waits>100000)$fatal(1,"host timeout");end
        if(host_rejected!==refused||fault)$fatal(1,"host reject mismatch");
      end
    endtask
    task store(input [15:0] addr,input [3:0] lanes,input [31:0] data);
      begin @(negedge clk);guest_valid=1;guest_write=1;guest_address=addr;guest_mask=lanes;guest_data=data;
        waits=0;while(!guest_ready)begin tick();waits=waits+1;if(waits>5000||fault)$fatal(1,"guest timeout");end
        tick();@(negedge clk);guest_valid=0;
      end
    endtask
    task read_check(input [15:0] addr,input [31:0] value);
      begin admin(6,0,addr,0);if(host_data!==value)$fatal(1,"image mismatch @%h got %h want %h",addr,host_data,value);checks=checks+1;end
    endtask
    initial begin
        repeat(2)tick();@(negedge clk);system_reset=0;while(!boot_ready)tick();
        // The existing RAM has a deterministic word-pattern initialization.
        for(i=0;i<49280;i=i+1)begin baseline[i]=32'(i)*32'h9e3779b9;expected[i]=baseline[i];end
        admin(0,0,0,0);
        store(0,4'b0001,32'h000000a1);expected[0][7:0]='ha1;
        store(0,4'b1000,32'hb2000000);expected[0][31:24]='hb2;
        store('h8000,4'b1100,32'hc3d40000);expected['h8000][31:16]='hc3d4;
        store('hc000,4'b0011,32'h00003a4b);expected['hc000][15:0]='h3a4b;
        if(allocated_pages!==3)$fatal(1,"first writes did not share canonical page");
        admin(2,0,0,0);if(frame!==1)$fatal(1,"frame 1");
        for(i=0;i<49280;i=i+1)read_check(i[15:0],expected[i]);
        admin(3,0,0,0);if(frame!==0||allocated_pages!==0)$fatal(1,"rewind");
        for(i=0;i<49280;i=i+1)read_check(i[15:0],baseline[i]);
        // Explicit host malformed and reserved range refusals.
        admin(6,0,'hc080,1);admin(1,0,0,1);
        admin(0,0,0,0);
        store(0,4'b1111,1);store(32,4'b1111,2);store(64,4'b1111,3);store(96,4'b1111,4);
        if(allocated_pages!==4)$fatal(1,"pool not full");
        // Fifth new page must never return ready or overwrite live data.
        @(negedge clk);guest_valid=1;guest_write=1;guest_address=128;guest_mask=15;guest_data='hdeadbeef;
        waits=0;while(!fault)begin tick();if(guest_ready)$fatal(1,"overflow ack");waits=waits+1;if(waits>5000)$fatal(1,"missing quarantine");end
        repeat(10)begin tick();if(!fault||guest_ready||host_ready)$fatal(1,"quarantine escaped");end
        if(dut.memory.ram[128]!==baseline[128])$fatal(1,"pool overflow mutated live memory");
        $display("owner full-image checks=%0d capacity=4 pages; overflow quarantined no mutation",checks);
        $finish;
    end
endmodule
