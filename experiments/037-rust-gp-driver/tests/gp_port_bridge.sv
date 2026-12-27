`timescale 1ns/1ps
// Raw GP word port used by the Rust codec. The harness does not encode or
// interpret segment kinds. Only the actual RTL GP transport does that.
module gp_port_bridge;
    reg clk=0,reset=1;
    reg[31:0] gp_out=0,word,prior;
    wire[31:0] gp_in,bus_wdata,bus_rdata;
    wire bus_valid,bus_write,bus_ready,bus_rsp_valid,bus_rsp_error,bus_rsp_ready;
    wire[5:0] bus_addr;
    gp_mailbox transport(clk,reset,gp_out,gp_in,bus_valid,bus_write,bus_addr,bus_wdata,bus_ready,bus_rsp_valid,bus_rsp_error,bus_rdata,bus_rsp_ready);
    wire sample_valid,sample_kind,active_video,image_valid;
    wire signed[15:0] sample;
    wire[31:0] sample_frame,display_tag;
    wire[6:0] sample_index;
    wire[15:0] pixel_x,pixel_y;
    wire[7:0] display_pixel;
    pooled_mailbox_console dut(.clk(clk),.display_clk(clk),.reset(reset),.bus_valid(bus_valid),.bus_write(bus_write),
        .bus_addr(bus_addr),.bus_wdata(bus_wdata),.bus_ready(bus_ready),.bus_rsp_valid(bus_rsp_valid),.bus_rsp_error(bus_rsp_error),
        .bus_rdata(bus_rdata),.bus_rsp_ready(bus_rsp_ready),.play_ready(1'b1),
        .sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),.sample_frame(sample_frame),.sample_index(sample_index),.active_video(active_video),.image_valid(image_valid),
        .pixel_x(pixel_x),.pixel_y(pixel_y),.display_tag(display_tag),.display_pixel(display_pixel));
    always #5 clk=~clk;
    integer rc,reads=0,writes=0,publications=0;
    integer i,samples=0,sent_samples=0,captured_count=0;
    integer sample_log[0:32767];
    reg[31:0] frames[0:32767],tag;
    reg kinds[0:32767];
    reg[6:0] indexes[0:32767];
    reg[7:0] raster[0:19199];
    reg capture_active=0,capture_started=0;
    always @(posedge clk)if(!reset&&sample_valid)begin
        if(samples>=32768)$fatal(1,"PCM overflow");
        sample_log[samples]=$signed(sample);frames[samples]=sample_frame;kinds[samples]=sample_kind;indexes[samples]=sample_index;
        samples=samples+1;
    end
    always @(posedge clk)begin
        #1;
        if(!reset&&active_video&&image_valid)begin
            if(display_tag>dut.confirmed_next)$fatal(1,"unconfirmed raster");
            if(capture_active&&display_tag==tag)begin
                if(pixel_x==0&&pixel_y==0&&!capture_started)begin capture_started=1;captured_count=0;end
                if(capture_started)begin
                    if(pixel_x!=captured_count%160||pixel_y!=captured_count/160)$fatal(1,"partial raster");
                    raster[captured_count]=display_pixel;captured_count=captured_count+1;
                    if(captured_count==19200)begin capture_active=0;capture_started=0;end
                end
            end
        end
    end
    reg[63:0] command;
    localparam STDIN=32'h80000000;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready)begin if(bus_write)writes=writes+1;else reads=reads+1;end
    initial begin
        repeat(4)@(negedge clk);reset=0;repeat(4300)@(negedge clk);
        $display("READY");$fflush();
        forever begin
            rc=$fscanf(STDIN,"%s",command);if(rc!=1)$fatal(1,"EOF");
            case(command)
                "P":begin
                    rc=$fscanf(STDIN,"%h",word);if(rc!=1)$fatal(1,"bad raw word");
                    if(word!=gp_out)begin
                        if(gp_out[31]!=gp_in[31])$fatal(1,"request changed before ACK");
                        prior=gp_out;
                        @(negedge clk);gp_out[30:0]=word[30:0];
                        repeat(2)@(negedge clk);
                        gp_out[31]=word[31];publications=publications+1;
                    end
                    repeat(2)@(negedge clk);$display("OK");
                end
                "R":begin repeat(3)@(negedge clk);$display("OK %08h",gp_in);end
                "D":begin
                    // Test-only read, never writes console memory.
                    $write("RAM");
                    for(i=0;i<4096;i=i+1)$write(" %08h",dut.console.mem.ram[i]);
                    $display("");
                end
                "V":begin
                    rc=$fscanf(STDIN,"%d",tag);if(rc!=1||tag!=dut.confirmed_next)$fatal(1,"bad capture target");
                    @(negedge clk);capture_active=1;capture_started=0;
                    wait(!capture_active&&!sample_valid);
                    $write("RASTER %0d ",tag);
                    for(i=0;i<19200;i=i+1)$write("%01h",raster[i][3:0]);
                    $display("");
                    $write("PCM %0d",samples-sent_samples);
                    for(i=sent_samples;i<samples;i=i+1)$write(" %0d,%0d,%0d,%0d",frames[i],kinds[i],indexes[i],sample_log[i]);
                    $display("");sent_samples=samples;
                end
                "Q":begin $display("BYE %0d %0d %0d",publications,reads,writes);$fflush();$finish;end
                default:$fatal(1,"unknown raw port operation");
            endcase
            $fflush();
        end
    end
    initial begin #1000000000;$fatal(1,"timeout");end
endmodule
