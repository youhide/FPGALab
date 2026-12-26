`timescale 1ns/1ps
module network_console_tb;
    localparam WORDS=4096,ADDR_BITS=$clog2(5*WORDS);
    reg clk=0,display_clk=0,reset=1,valid=0,correction_player=0,inject_error=0;
    reg[1:0] op=0,p1=0,p2=0,correction_input=0;
    reg[31:0] correction_frame=0,error_index=0;
    wire ready,done,rejected,fault,publish;
    wire host_ready,host_done,host_rejected,cpu_valid;
    reg confirm_valid=0,render_start=0,play_ready=0;
    reg[31:0] confirm_frame=0;
    wire confirm_ready,confirm_done,confirm_rejected,render_allowed;
    wire raw_rsp_valid,raw_rsp_ready,gate_valid,gate_confirm,gate_ready,gate_done,gate_rejected;
    wire [31:0] gate_frame,confirmed_next,event_frame,sample_frame,begin_tag,display_tag;
    wire [1:0] gate_events;
    wire event_valid,event_ready,event_kind,sample_valid,sample_kind;
    wire signed[15:0] sample;
    wire[6:0] sample_index;
    wire render_ready,begin_valid,begin_ready,pixel_valid,pixel_ready,active_video,image_valid;
    wire[7:0] pixel_data,display_pixel;
    wire[15:0] pixel_x,pixel_y;
    wire[255:0] published_regs,core_restore_regs,core_rsp_regs;
    wire undo_valid,undo_ready,undo_done,undo_rejected,undo_fault,frame_open;
    wire[1:0] undo_op;
    wire[11:0] undo_address,core_write_address,load_addr;
    wire[31:0] undo_data,undo_target,memory_frame,core_write_data,load_data;
    wire core_req_valid,core_req_ready,core_restore,core_rsp_valid,core_rsp_ready,core_rsp_error;
    wire[3:0] core_inputs;
    wire core_write_valid,core_write_ready,core_write_done,core_write_error,load_valid,load_ready,load_rsp_valid,load_error,load_rsp_ready;
    wire a_valid,a_write,a_ready,a_rsp_valid,a_error,a_rsp_ready;
    wire[ADDR_BITS-1:0] a_addr,addr;
    wire[31:0] a_wdata,a_rdata,wdata,rdata;
    wire req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    hybrid_rollback #(.REG_BITS(256),.INITIAL_REGS(256'd0)) ctrl(clk,reset,cpu_valid,op,p1,p2,correction_frame,correction_player,correction_input,
        ready,done,rejected,fault,publish,published_regs,undo_valid,undo_op,undo_address,undo_data,undo_target,
        undo_ready,undo_done,undo_rejected,undo_fault,memory_frame,core_req_valid,core_req_ready,core_restore,
        core_inputs,core_restore_regs,core_rsp_valid,core_rsp_ready,core_rsp_error,core_rsp_regs,
        core_write_valid,core_write_ready,core_write_address,core_write_data,core_write_done,core_write_error);
    page_undo undo(clk,reset,undo_valid,undo_op,undo_address,undo_data,undo_target,undo_ready,undo_done,
        undo_rejected,undo_fault,frame_open,memory_frame,a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rdata,a_rsp_ready);
    memory_arbiter #(.ADDR_BITS(ADDR_BITS)) arb(clk,reset,a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rsp_ready,a_rdata,
        load_valid,load_addr,load_ready,load_rsp_valid,load_error,load_rsp_ready,load_data,
        req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rsp_ready,rdata);
    memory_model mem(clk,reset,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready,inject_error,error_index);
    tiny_cpu cpu(clk,reset,core_req_valid,core_restore,core_inputs,core_restore_regs,core_req_ready,
        raw_rsp_valid,core_rsp_error,raw_rsp_ready,core_rsp_regs,
        core_write_valid,core_write_ready,core_write_done,core_write_error,core_write_address,core_write_data,
        load_valid,load_ready,load_rsp_valid,load_error,load_rsp_ready,load_addr,load_data);
    always #5 clk=~clk;

    confirmation_bridge bridge(clk,reset,valid,op,correction_frame,published_regs[31:0],
        host_ready,host_done,host_rejected,cpu_valid,ready,done,rejected,fault,confirmed_next,
        confirm_valid,confirm_frame,confirm_ready,confirm_done,confirm_rejected,render_allowed,
        raw_rsp_valid,core_restore,core_rsp_error,core_rsp_regs,core_rsp_ready,core_rsp_valid,raw_rsp_ready,
        gate_valid,gate_confirm,gate_frame,gate_events,gate_ready,gate_done,gate_rejected);
    event_gate #(.WINDOW_BITS(2)) audio_gate(clk,reset,gate_valid,gate_confirm,gate_frame,gate_events,
        gate_ready,gate_done,gate_rejected,confirmed_next,event_valid,event_ready,event_frame,event_kind);
    test_pulse audio_sink(clk,reset,event_valid,event_kind,event_frame,event_ready,
        sample_valid,play_ready,sample,sample_frame,sample_kind,sample_index);
    console_renderer render(clk,reset,render_start&&render_allowed,published_regs,
        render_ready,begin_valid,begin_tag,begin_ready,pixel_valid,pixel_data,pixel_ready);
    frame_presenter video(clk,reset,begin_valid,begin_tag,begin_ready,pixel_valid,pixel_data,pixel_ready,1'b0,
        display_clk,reset,active_video,image_valid,pixel_x,pixel_y,display_tag,display_pixel);
    always #7 display_clk=~display_clk;

    // A live, line-oriented test adapter; the host never gives the RTL an oracle.
    integer cycles=0,command_count=0,host_rejects=0,confirm_rejects=0;
    integer samples=0,events=0,sent_samples=0;
    integer sample_log[0:32767];
    reg[31:0] frame_log[0:32767];
    reg kind_log[0:32767];
    integer index_log[0:32767];
    reg[7:0] raster[0:19199];
    integer captured_count=0,rc,i,k,operation,a,b,target,player,buttons,expected_fail;
    reg[31:0] capture_tag=0;
    reg[31:0] authorized_next=0;
    reg capture_active=0;
    reg[8*16-1:0] command;
    localparam STDIN=32'h80000000;
    always @(negedge clk)begin cycles=cycles+1;play_ready=cycles%4!=0;end
    always @(posedge clk)if(!reset)begin
        if(gate_done&&gate_rejected&&!bridge.confirm_running)$fatal(1,"unexpected audio rejection");
        if(event_valid&&event_ready)begin
            if(event_frame>=authorized_next)$fatal(1,"unconfirmed event");
            events=events+1;
        end
        if(sample_valid&&play_ready)begin
            if(sample_frame>=authorized_next||samples>=32768)$fatal(1,"unexpected PCM");
            sample_log[samples]=$signed(sample);frame_log[samples]=sample_frame;
            kind_log[samples]=sample_kind;index_log[samples]=sample_index;samples=samples+1;
        end
    end
    always @(posedge display_clk)begin
        #1;
        if(!reset&&active_video&&image_valid)begin
            if(display_tag>authorized_next)$fatal(1,"speculative image");
            if(capture_active&&display_tag==capture_tag)begin
                if(pixel_x!=captured_count%160||pixel_y!=captured_count/160)$fatal(1,"incomplete raster");
                raster[captured_count]=display_pixel;captured_count=captured_count+1;
                if(captured_count==19200)capture_active=0;
            end
        end
    end
    task automatic host_command(input[1:0] operation,a,b,input[31:0] target,input player,input[1:0] buttons,input fail_expected);
        integer ticks;
        begin
            @(negedge clk);if(!host_ready)$fatal(1,"host not ready");
            valid=1;op=operation;p1=a;p2=b;correction_frame=target;correction_player=player;correction_input=buttons;
            @(posedge clk);#1;ticks=1;
            while(!host_done)begin
                @(negedge clk);valid=0;@(posedge clk);#1;ticks=ticks+1;
                if(ticks>20000)$fatal(1,"host timeout");
            end
            if(host_rejected!==fail_expected||fault)$fatal(1,"host result");
            command_count=command_count+1;if(fail_expected)host_rejects=host_rejects+1;
            @(negedge clk);valid=0;
        end
    endtask
    task automatic confirm(input[31:0] f,input fail_expected);
        integer ticks;
        begin
            @(negedge clk);if(!confirm_ready)$fatal(1,"confirm not ready");
            confirm_valid=1;confirm_frame=f;
            @(posedge clk);#1;ticks=1;
            while(!confirm_done)begin
                @(negedge clk);confirm_valid=0;@(posedge clk);#1;ticks=ticks+1;
                if(ticks>1000)$fatal(1,"confirm timeout");
            end
            if(confirm_rejected!==fail_expected)$fatal(1,"confirm result");
            if(fail_expected)confirm_rejects=confirm_rejects+1;
            @(negedge clk);confirm_valid=0;
            @(posedge clk);#1;
        end
    endtask

    initial begin
        @(posedge clk);#1;
        for(i=0;i<WORDS;i=i+1)mem.ram[i]=32'(i)*32'h9e3779b9;
        repeat(3)@(negedge clk);reset=0;
        @(posedge clk);#1;
        $display("READY");$fflush();
        forever begin
            rc=$fscanf(STDIN,"%s",command);
            if(rc!=1)$fatal(1,"unexpected input EOF");
            case(command)
                "H":begin
                    rc=$fscanf(STDIN,"%d %d %d %d %d %d %d",operation,a,b,target,player,buttons,expected_fail);
                    if(rc!=7)$fatal(1,"bad host command");
                    host_command(operation[1:0],a[1:0],b[1:0],target,player[0],buttons[1:0],expected_fail[0]);
                    $display("OK %064h",published_regs);
                end
                "C":begin
                    rc=$fscanf(STDIN,"%d",target);
                    if(rc!=1||target!=authorized_next)$fatal(1,"bad confirmation");
                    authorized_next=authorized_next+1;
                    confirm(target,0);
                    $display("OK %0d",confirmed_next);
                end
                "S":begin
                    $write("STATE %064h %0d %0d %0d %0d",published_regs,memory_frame,confirmed_next,events,render_allowed);
                    for(k=0;k<WORDS;k=k+1)$write(" %08h",mem.ram[k]);
                    $display("");
                end
                "P":begin
                    if(!render_allowed||published_regs[31:0]!=authorized_next)$fatal(1,"render before confirmation");
                    wait(render_ready);
                    @(negedge clk);capture_tag=published_regs[31:0];captured_count=0;capture_active=1;
                    render_start=1;@(posedge clk);#1;@(negedge clk);render_start=0;
                    wait(!capture_active&&!sample_valid);
                    $write("RASTER %0d ",capture_tag);
                    for(k=0;k<19200;k=k+1)$write("%01h",raster[k][3:0]);
                    $display("");
                    $write("PCM %0d",samples-sent_samples);
                    for(k=sent_samples;k<samples;k=k+1)
                        $write(" %0d,%0d,%0d,%0d",frame_log[k],kind_log[k],index_log[k],sample_log[k]);
                    $display("");sent_samples=samples;
                end
                "Q":begin $display("BYE");$fflush();$finish;end
                default:$fatal(1,"unknown host command");
            endcase
            $fflush();
        end
    end
    initial begin #1000000000;$fatal(1,"simulation timeout");end
endmodule
