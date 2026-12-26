`timescale 1ns/1ps
module audio_tb;
    localparam[31:0] START=32'hffff_fffc;
    reg clk=0,reset=1,cmd_valid=0,cmd_confirm=0,sample_ready=0;
    reg[31:0] cmd_frame=0;
    reg[1:0] cmd_events=0;
    wire cmd_ready,done,rejected,event_valid,event_ready,event_kind,sample_valid,sample_kind;
    wire[31:0] event_frame,next_frame,sample_frame;
    wire signed[15:0] sample;
    wire[6:0] sample_index;
    event_gate #(.RESET_FRAME(START)) gate(clk,reset,cmd_valid,cmd_confirm,cmd_frame,cmd_events,
        cmd_ready,done,rejected,next_frame,event_valid,event_ready,event_frame,event_kind);
    test_pulse pulse(clk,reset,event_valid,event_kind,event_frame,event_ready,sample_valid,sample_ready,sample,sample_frame,sample_kind,sample_index);
    always #5 clk=~clk;

    integer accepted=0,samples=0,cmd_count=0,failures=0,event_stalls=0,sample_stalls=0,cycles=0;
    reg[31:0] expected_frame[0:6];
    reg expected_kind[0:6];
    integer sample_file,event_file,index,expected_value,segment;
    reg[4095:0] capture_path,events_path;
    reg event_stalled=0,sample_stalled=0;
    reg[32:0] event_payload;
    reg[55:0] sample_payload;
    always @(negedge clk)begin cycles=cycles+1;sample_ready=(cycles%4!=0);end
    always @(posedge clk)if(!reset)begin
        if(event_stalled&&(!event_valid||{event_frame,event_kind}!==event_payload))$fatal(1,"event changed under stall");
        if(sample_stalled&&(!sample_valid||{sample_frame,sample_kind,sample_index,sample}!==sample_payload))$fatal(1,"sample changed under stall");
        event_stalled<=event_valid&&!event_ready;
        sample_stalled<=sample_valid&&!sample_ready;
        if(event_valid&&!event_ready)begin event_payload<={event_frame,event_kind};event_stalls=event_stalls+1;end
        if(sample_valid&&!sample_ready)begin sample_payload<={sample_frame,sample_kind,sample_index,sample};sample_stalls=sample_stalls+1;end
        if(event_valid&&event_ready)begin
            if(accepted>=7||event_frame!==expected_frame[accepted]||event_kind!==expected_kind[accepted])
                $fatal(1,"unexpected/repeated event index %d frame %h kind %d",accepted,event_frame,event_kind);
            $fdisplay(event_file,"%08x %d",event_frame,event_kind);
            accepted=accepted+1;
        end
        if(sample_valid&&sample_ready)begin
            segment=samples/128;index=samples%128;
            if(segment>=7||sample_frame!==expected_frame[segment]||sample_kind!==expected_kind[segment]||sample_index!=index)
                $fatal(1,"sample provenance/order changed");
            // Independent arithmetic reference; compare every signed sample.
            expected_value=4096-32*index;
            if((index/(sample_kind?8:4))%2)expected_value=-expected_value;
            if($signed(sample)!=expected_value)$fatal(1,"sample mismatch %d",samples);
            $fdisplay(sample_file,"%d",$signed(sample));
            samples=samples+1;
        end
    end

    task automatic command(input confirm,input[31:0] frame,input[1:0] mask,input expected_reject);
        integer ticks;
        begin
            @(negedge clk);if(!cmd_ready)$fatal(1,"command while busy");
            cmd_valid=1;cmd_confirm=confirm;cmd_frame=frame;cmd_events=mask;
            @(posedge clk);#1;ticks=1;
            while(!done)begin
                @(negedge clk);cmd_valid=0;@(posedge clk);#1;ticks=ticks+1;
                if(ticks>1000)$fatal(1,"test timeout");
            end
            if(rejected!==expected_reject||!cmd_ready)$fatal(1,"command mismatch");
            cmd_count=cmd_count+1;if(rejected)failures=failures+1;
            @(negedge clk);cmd_valid=0;
        end
    endtask

    initial begin
        if(!$value$plusargs("capture=%s",capture_path)||!$value$plusargs("events=%s",events_path))$fatal(1,"missing output paths");
        sample_file=$fopen(capture_path,"w");event_file=$fopen(events_path,"w");
        if(!sample_file||!event_file)$fatal(1,"capture open failed");
        expected_frame[0]=START;expected_kind[0]=0;
        expected_frame[1]=START;expected_kind[1]=1;
        expected_frame[2]=START+1;expected_kind[2]=1;
        expected_frame[3]=START+2;expected_kind[3]=1;
        expected_frame[4]=START+5;expected_kind[4]=0;
        expected_frame[5]=START+7;expected_kind[5]=1;
        expected_frame[6]=START+8;expected_kind[6]=0;
        repeat(3)@(negedge clk);reset=0;
        command(0,START+2,2,0);command(0,START,3,0);
        command(0,START+1,1,0);command(0,START+1,2,0); // replace prediction
        command(0,START+8,1,1);command(1,START+2,0,1); // too far/out of order
        if(accepted!=0||samples!=0)$fatal(1,"speculative sound escaped");
        command(1,START,0,0);
        command(0,START+8,1,0); // ring slot now reusable
        command(1,START+1,0,0);command(1,START+1,0,1);
        command(1,START+2,0,0);command(0,START,3,1);
        command(0,START+3,0,0);command(1,START+3,0,0);
        command(0,START+4,3,0);command(0,START+4,0,0);command(1,START+4,0,0);
        command(1,START+5,0,1); // absent is different from an explicitly empty frame
        command(0,START+5,1,0);command(1,START+5,0,0);
        command(0,START+6,1,0);command(0,START+6,0,0);command(1,START+6,0,0);
        command(0,START+7,2,0);command(1,START+7,0,0);command(1,START+8,0,0);
        wait(!sample_valid&&accepted==7);
        repeat(5)@(negedge clk);
        if(samples!=896||next_frame!=START+32'd9||event_stalls==0||sample_stalls==0)
            $fatal(1,"missing samples or wrap coverage");
        // A queued speculative event must not survive a session reset.
        command(0,next_frame,3,0);
        @(negedge clk);reset=1;@(posedge clk);#1;
        if(event_valid||sample_valid||next_frame!=START)$fatal(1,"reset leaked queued event");
        @(negedge clk);reset=0;
        command(1,START,0,1);
        if(accepted!=7||samples!=896)$fatal(1,"reset replayed audio");
        $display("PASS: %0d gate commands, %0d rejections, %0d confirmed events, %0d exact PCM samples",cmd_count,failures,accepted,samples);
        $display("Backpressure: %0d event cycles, %0d sample cycles; frame wrap, replacement and reset passed",event_stalls,sample_stalls);
        $fclose(sample_file);$fclose(event_file);$finish;
    end
    initial begin #100000;$fatal(1,"simulation did not complete");end
endmodule
