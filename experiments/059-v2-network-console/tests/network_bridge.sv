`timescale 1ns/1ps
// Raw 16-bit word exchanges. No GP kind encoding in this SV host harness.
module word_bridge;
    reg clk=0,reset=1,io_enable=0,fp_enable=0,io_strobe=0;
    reg [15:0] host_word=0,incoming;
    wire [45:0] hps_bus;
    assign hps_bus[31:16]=host_word;
    assign hps_bus[35:33]={fp_enable,io_enable,io_strobe};
    wire [7:0] r,g,b;
    wire [15:0] al,ar;
    emu dut(.CLK_50M(clk),.RESET(reset),.HPS_BUS(hps_bus),.VGA_R(r),.VGA_G(g),.VGA_B(b),.AUDIO_L(al),.AUDIO_R(ar));
    always #5 clk=~clk;
    integer rc,n,i,sessions=0,reads=0,writes=0,words=0;reg session_open=0;
    reg [63:0] command;
    reg [15:0] replies[0:2];
    integer samples=0,sent_samples=0,bank_offset;
    integer sample_log[0:32767];
    reg[31:0] frames[0:32767],tag;
    reg kinds[0:32767];
    reg authorized=0,authorized_kind;
    reg[31:0] authorized_frame;
    always @(posedge clk)begin
        if(dut.core_reset)authorized<=0;
        else if(dut.console.event_valid&&dut.console.console.event_ready)begin
            authorized<=1;authorized_kind<=dut.console.event_kind;authorized_frame<=dut.console.event_frame;
        end
    end
    reg[6:0] indexes[0:32767];
    always @(posedge clk)if(!dut.core_reset&&dut.sample_valid&&dut.pcm_ready)begin
        if(samples>=32768||!authorized||dut.sample_frame!==authorized_frame||dut.sample_kind!==authorized_kind)$fatal(1,"PCM without accepted confirmed event");
        sample_log[samples]=$signed(dut.sample);frames[samples]=dut.sample_frame;kinds[samples]=dut.sample_kind;indexes[samples]=dut.sample_index;samples=samples+1;
    end
    localparam STDIN=32'h80000000;
    always @(posedge clk)if(!dut.core_reset&&dut.bus_valid&&dut.bus_ready)begin if(dut.bus_write)writes=writes+1;else reads=reads+1;end
    task automatic word(input[15:0] data,output[15:0] reply);
        begin @(negedge clk);host_word=data;io_strobe=1;@(negedge clk);io_strobe=0;reply=hps_bus[15:0];end
    endtask
    initial begin
        repeat(4)@(negedge clk);
`ifdef ACTUAL_HPS
        io_enable=1;word(16'h0001,incoming);word(0,incoming);@(negedge clk);io_enable=0;repeat(2)@(negedge clk);
        io_enable=1;word(16'h001e,incoming);for(i=0;i<8;i=i+1)word(0,incoming);@(negedge clk);io_enable=0;repeat(2)@(negedge clk);
`endif
        reset=0;repeat(4500)@(negedge clk);$display("READY");$fflush();
        forever begin
            rc=$fscanf(STDIN,"%s",command);if(rc!=1)$fatal(1,"EOF");
            case(command)
                "B":begin
                    if(session_open)$fatal(1,"nested UIO session");
                    @(negedge clk);io_enable=1;session_open=1;words=0;
                    $display("OK");$fflush();
                end
                "W":begin
                    if(!session_open)$fatal(1,"word outside UIO session");
                    rc=$fscanf(STDIN,"%h",incoming);if(rc!=1)$fatal(1,"word");
                    word(incoming,replies[0]);words=words+1;
                    $display("OK %04h",replies[0]);$fflush();
                end
                "E":begin
                    if(!session_open)$fatal(1,"end outside UIO session");
                    @(negedge clk);io_enable=0;session_open=0;repeat(2)@(negedge clk);sessions=sessions+1;
                    $display("OK");$fflush();
                end
                "I":begin
                    if(session_open)$fatal(1,"idle with selected UIO");
                    rc=$fscanf(STDIN,"%d",n);
                    if(rc!=1||n<1||n>100000)$fatal(1,"invalid idle interval");
                    repeat(n)@(negedge clk);$display("OK");$fflush();
                end
                "D":begin
                    if(session_open)$fatal(1,"diagnostic read while selected");
                    $write("RAM");
                    for(i=0;i<4096;i=i+1)$write(" %08h",dut.console.console.mem.ram[i]);
                    $display("");$fflush();
                end
                "V":begin
                    if(session_open)$fatal(1,"diagnostic capture while selected");
                    rc=$fscanf(STDIN,"%d",tag);if(rc!=1||tag!=dut.console.confirmed_next)$fatal(1,"bad capture");
                    // Wait for the actual front bank publication. Read the complete
                    // 160x120 source bank, not a surrogate software image.
                    wait(dut.image_valid && dut.display_tag==tag);
                    wait(!dut.sample_valid && !dut.console.event_valid);
                    bank_offset=dut.console.console.video.front_bank?19200:0;
                    $write("RASTER %0d ",tag);
                    for(i=0;i<19200;i=i+1)$write("%01h",dut.console.console.video.pixels[bank_offset+i][3:0]);
                    $display("");
                    $write("PCM %0d",samples-sent_samples);
                    for(i=sent_samples;i<samples;i=i+1)$write(" %0d,%0d,%0d,%0d",frames[i],kinds[i],indexes[i],sample_log[i]);
                    $display("");sent_samples=samples;$fflush();
                end
                "Q":begin if(session_open)$fatal(1,"unclosed UIO at shutdown");$display("BYE %0d %0d %0d",sessions,reads,writes);$fflush();$finish;end
                default:$fatal(1,"unknown transaction");
            endcase
        end
    end
    initial begin #2000000000;$fatal(1,"timeout");end
endmodule
