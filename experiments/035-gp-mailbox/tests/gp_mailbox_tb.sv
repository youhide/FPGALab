`timescale 1ns/1ps
module gp_mailbox_tb;
    reg clk=0,reset=1;
    reg[31:0] gp_out=0;
    wire[31:0] gp_in,bus_wdata;
    wire bus_valid,bus_write,bus_rsp_ready;
    wire[5:0] bus_addr;
    reg bus_rsp_valid=0,bus_rsp_error=0;
    reg[31:0] bus_rdata=0;
    reg[31:0] mem[0:63];
    integer cycles=0,latency=0,reads=0,writes=0,segments=0,stalled=0;
    reg pending=0,pending_write;
    reg[5:0] pending_addr;
    reg[31:0] pending_data;
    wire bus_ready=!pending&&!bus_rsp_valid&&(cycles%5==2)&&!reset;
    gp_mailbox dut(clk,reset,gp_out,gp_in,bus_valid,bus_write,bus_addr,bus_wdata,bus_ready,bus_rsp_valid,bus_rsp_error,bus_rdata,bus_rsp_ready);
    always #10 clk=~clk;
    reg prev_stalled=0;
    reg[38:0] prev_fields;
    always @(posedge clk)begin
        if(reset)begin pending<=0;bus_rsp_valid<=0;bus_rsp_error<=0;cycles=0;prev_stalled<=0;end
        else begin
            cycles=cycles+1;
            if(prev_stalled&&(!bus_valid||{bus_write,bus_addr,bus_wdata}!==prev_fields))$fatal(1,"request changed while stalled");
            prev_stalled<=bus_valid&&!bus_ready;prev_fields<={bus_write,bus_addr,bus_wdata};
            if(bus_valid&&!bus_ready)stalled=stalled+1;
            if(bus_valid&&bus_ready)begin
                pending<=1;pending_write<=bus_write;pending_addr<=bus_addr;pending_data<=bus_wdata;latency<=1+(cycles%9);
                if(bus_write)writes=writes+1;else reads=reads+1;
            end
            if(pending)begin
                if(latency>0)latency<=latency-1;
                else begin
                    pending<=0;bus_rsp_valid<=1;bus_rsp_error<=pending_addr==63;
                    if(pending_addr!=63)begin
                        if(pending_write)mem[pending_addr]<=pending_data;else bus_rdata<=mem[pending_addr];
                    end
                end
            end
            if(bus_rsp_valid&&bus_rsp_ready)bus_rsp_valid<=0;
        end
    end
    task automatic transfer(input[2:0] kind,input[27:0] body,input[2:0] code,input[15:0] data);
        integer wait_count,r0,w0;
        reg phase;
        reg[31:0] response;
        begin
            #(3+segments%17);gp_out[30:0]={kind,body};
            #(25+segments%11);phase=!gp_out[31];gp_out[31]=phase;wait_count=0;
            while(gp_in[31]!==phase)begin @(negedge clk);wait_count=wait_count+1;if(wait_count>60)$fatal(1,"ack timeout");end
            if(gp_in!=={phase,code,12'b0,data})$fatal(1,"bad response for kind %0d expected %h got %h",kind,{phase,code,12'b0,data},gp_in);
            response=gp_in;r0=reads;w0=writes;segments=segments+1;
            // Simulated retry of the same held toggle and payload.
            repeat(3+segments%7)@(negedge clk);
            if(gp_in!==response||reads!=r0||writes!=w0)$fatal(1,"duplicate bus request");
        end
    endtask
    integer i;
    reg[31:0] v;
    initial begin
        for(i=0;i<64;i=i+1)mem[i]=32'h76543210^i;
        repeat(4)@(negedge clk);reset=0;repeat(8)@(negedge clk);
        transfer(2,0,3,0); transfer(3,0,3,0); transfer(7,0,2,0);
        for(i=0;i<63;i=i+1)begin
            v=32'h89abcdef^(i*32'h9e3779b9);
            transfer(1,{6'd0,6'(i),v[15:0]},0,0);
            if(i%8==0)transfer(0,28'(i),3,0);
            transfer(2,{12'd0,v[31:16]},0,0);
            if(mem[i]!==v)$fatal(1,"write mismatch");
            transfer(0,28'(i),0,v[15:0]);
            transfer(3,0,0,v[31:16]);
            transfer(3,0,0,v[31:16]);  // cached high half must not re-read the bus
        end
        transfer(0,63,1,0);transfer(3,0,3,0);
        transfer(1,{6'd0,6'd63,16'h1234},0,0);transfer(2,28'h0005678,1,0);
        transfer(1,{6'd0,6'd0,16'h9999},0,0);transfer(4,0,0,0);transfer(2,0,3,0);
        transfer(1,{6'd0,6'd3,16'h5555},0,0);
        // Reset with an unfinished low half, then align to a fresh request phase.
        @(negedge clk);reset=1;repeat(4)@(negedge clk);reset=0;repeat(8)@(negedge clk);
        transfer(2,0,3,0);
        if(reads!=64||writes!=64||mem[3]!== (32'h89abcdef^(3*32'h9e3779b9)))$fatal(1,"counts/reset");
        $display("PASS: %0d GP segments, %0d bus reads, %0d bus writes, %0d stalled cycles; held retries, malformed packets, abort and partial-write reset",segments,reads,writes,stalled);
        $finish;
    end
endmodule
