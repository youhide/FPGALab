`timescale 1ns/1ps
`ifndef CONSOLE_MODULE
`define CONSOLE_MODULE mailbox_console
`endif
module mmio_bridge;
    reg clk=0,reset=1,play_ready=0;
    reg[31:0] gp_out=0;
    wire[31:0] gp_in,bus_wdata;
    wire bus_valid,bus_write,bus_rsp_ready;
    wire[5:0] bus_addr;
    wire bus_ready,bus_rsp_valid,bus_rsp_error;
    wire[31:0] bus_rdata;
    gp_mailbox transport(clk,reset,gp_out,gp_in,bus_valid,bus_write,bus_addr,bus_wdata,
        bus_ready,bus_rsp_valid,bus_rsp_error,bus_rdata,bus_rsp_ready);
    wire sample_valid,sample_kind,active_video,image_valid;
    wire signed[15:0] sample;
    wire[31:0] sample_frame,display_tag;
    wire[6:0] sample_index;
    wire[15:0] pixel_x,pixel_y;
    wire[7:0] display_pixel;
    `CONSOLE_MODULE dut(.clk(clk),.display_clk(clk),.reset(reset),
        .bus_valid(bus_valid),.bus_write(bus_write),.bus_addr(bus_addr),.bus_wdata(bus_wdata),
        .bus_ready(bus_ready),.bus_rsp_valid(bus_rsp_valid),.bus_rsp_error(bus_rsp_error),.bus_rdata(bus_rdata),.bus_rsp_ready(bus_rsp_ready),
        .play_ready(play_ready),.sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),.sample_frame(sample_frame),.sample_index(sample_index),
        .active_video(active_video),.image_valid(image_valid),.pixel_x(pixel_x),.pixel_y(pixel_y),.display_tag(display_tag),.display_pixel(display_pixel));
    always #5 clk=~clk;
    integer cycles=0,reads=0,writes=0,errors=0;
    integer samples=0,sent_samples=0,captured_count=0,rc,i,address;
    integer sample_log[0:32767];
    reg[31:0] frames[0:32767];
    reg kinds[0:32767];
    reg[6:0] indexes[0:32767];
    reg[7:0] raster[0:19199];
    reg[31:0] word,tag;
    reg capture_active=0,capture_started=0;
    reg[8*8-1:0] command;
    localparam STDIN=32'h80000000;
`ifdef CHECK_POOLED
    integer peak_pages=0, retirements=0;
    reg[31:0] old_floor=0;
    always @(posedge clk)if(!reset&&dut.console.boot_ready)begin
        if(dut.console.allocated_pages>4||dut.console.fault)$fatal(1,"pooled console fault or capacity overflow");
        if(dut.console.allocated_pages>peak_pages)peak_pages=dut.console.allocated_pages;
        if(dut.console.retained_floor!=old_floor)begin old_floor=dut.console.retained_floor;retirements=retirements+1;end
    end
`endif
    always @(negedge clk)begin cycles=cycles+1;play_ready=cycles%4!=0;end
    always @(posedge clk)if(!reset&&sample_valid&&play_ready)begin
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
    integer gp_segments=0,physical_reads=0,physical_writes=0;
    always @(posedge clk)if(!reset&&bus_valid&&bus_ready)begin
        if(bus_write)physical_writes=physical_writes+1;else physical_reads=physical_reads+1;
    end
    task automatic segment(input[2:0] kind,input[27:0] body,output[2:0] code,output[15:0] data);
        integer ticks,r0,w0;
        reg phase;
        reg [31:0] previous;
        begin
            #(2+gp_segments%7);gp_out[30:0]={kind,body};
            #(12+gp_segments%5);phase=!gp_out[31];gp_out[31]=phase;ticks=0;
            while(gp_in[31]!==phase)begin @(negedge clk);ticks=ticks+1;if(ticks>200)$fatal(1,"GP timeout");end
            code=gp_in[30:28];data=gp_in[15:0];
            if(gp_in[27:16]!==0)$fatal(1,"reserved reply bits");
            previous=gp_in;r0=physical_reads;w0=physical_writes;gp_segments=gp_segments+1;
            repeat(2+gp_segments%3)@(negedge clk);
            if(gp_in!==previous||physical_reads!=r0||physical_writes!=w0)$fatal(1,"GP held request duplicated");
        end
    endtask
    task automatic transaction(input bit write,input[5:0] addr,input[31:0] value);
        reg[31:0] result;
        reg[2:0] code;
        reg[15:0] lo,hi;
        integer r0,w0;
        begin
            r0=physical_reads;w0=physical_writes;
            if(write)begin
                segment(1,{6'd0,addr,value[15:0]},code,lo);
                if(code!=0)$fatal(1,"write staging rejected");
                segment(2,{12'd0,value[31:16]},code,hi);
                result=0;writes=writes+1;
                if(physical_writes!=w0+1||physical_reads!=r0)$fatal(1,"wrong bus write count");
            end else begin
                segment(0,{22'd0,addr},code,lo);
                if(code==0)begin segment(3,0,code,hi);result={hi,lo};end
                else result=0;
                reads=reads+1;
                if(physical_reads!=r0+1||physical_writes!=w0)$fatal(1,"wrong bus read count");
            end
            if(code==1)begin errors=errors+1;$display("ERR");end
            else if(code==0)$display("OK %08h",result);
            else $fatal(1,"unexpected GP protocol error %0d",code);
        end
    endtask
    initial begin
        repeat(3)@(negedge clk);reset=0;repeat(8)@(negedge clk);
        $display("READY");$fflush();
        forever begin
            rc=$fscanf(STDIN,"%s",command);
            if(rc!=1)$fatal(1,"unexpected EOF");
            case(command)
                "R":begin rc=$fscanf(STDIN,"%d",address);if(rc!=1||address<0||address>63)$fatal(1,"bad read");transaction(0,address[5:0],0);end
                "W":begin rc=$fscanf(STDIN,"%d %h",address,word);if(rc!=2||address<0||address>63)$fatal(1,"bad write");transaction(1,address[5:0],word);end
                "D":begin
                    // Test-only diagnostic path; no state is ever written hierarchically.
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
                "Q":begin
`ifdef CHECK_POOLED
                    if(peak_pages<1||peak_pages>4||retirements<5||old_floor<20||old_floor>24)$fatal(1,"missing pooled retirement across six windows");
                    $fdisplay(32'h80000002,"POOLED RTL: peak %0d pages, %0d confirmed retirements, floor %0d",peak_pages,retirements,old_floor);
`endif
                    $fdisplay(32'h80000002,"GP RTL: %0d acknowledged segments, %0d actual reads, %0d actual writes",gp_segments,physical_reads,physical_writes);
                    if(physical_reads!=reads||physical_writes!=writes)$fatal(1,"GP count mismatch");
                    $display("BYE %0d %0d %0d",reads,writes,errors);$fflush();$finish;
                end
                default:$fatal(1,"unknown command");
            endcase
            $fflush();
        end
    end
    initial begin #1000000000;$fatal(1,"timeout");end
endmodule
