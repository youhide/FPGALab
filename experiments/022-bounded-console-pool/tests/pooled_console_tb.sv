`timescale 1ns/1ps
// Re-run the complete experiment 013 output/rollback oracle against the new,
// synthesizable integrated top and boot-initialized on-chip word RAM.
module pooled_console_tb #(parameter VIDEO_SHARED_CLOCK=1);
    localparam WORDS=4096;
    reg clk=0,independent_clk=0,system_reset=1,valid=0,correction_player=0;
    wire display_clk=VIDEO_SHARED_CLOCK?clk:independent_clk;
    wire boot_ready;
    wire reset=system_reset||!boot_ready;
    reg[1:0] op=0,p1=0,p2=0,correction_input=0;
    reg[31:0] correction_frame=0;
    reg confirm_valid=0,render_start=0,play_ready=0;
    reg[31:0] confirm_frame=0;
    wire host_ready,host_done,host_rejected,fault;
    wire confirm_ready,confirm_done,confirm_rejected,render_allowed,render_ready;
    wire event_valid,event_kind,sample_valid,sample_kind,active_video,image_valid;
    wire[31:0] confirmed_next,event_frame,sample_frame,display_tag,memory_frame;
    wire signed[15:0] sample;
    wire[6:0] sample_index;
    wire[7:0] display_pixel;
    wire[15:0] pixel_x,pixel_y;
    wire[255:0] published_regs;
    wire[31:0] retained_floor;
    wire[2:0] allocated_pages;
    integer peak_pages=0,retirements=0;
    reg[31:0] last_floor=0;
    always @(posedge clk)if(!reset)begin
        if(allocated_pages>4)$fatal(1,"pool overflow");
        if(allocated_pages>peak_pages)peak_pages=allocated_pages;
        if(retained_floor!=last_floor)begin retirements=retirements+1;last_floor=retained_floor;end
    end
    wire event_ready=dut.event_ready;
    pooled_console_top #(.VIDEO_SHARED_CLOCK(VIDEO_SHARED_CLOCK)) dut(.clk(clk),.display_clk(display_clk),.system_reset(system_reset),.boot_ready(boot_ready),
        .valid(valid),.op(op),.p1(p1),.p2(p2),.correction_frame(correction_frame),
        .correction_player(correction_player),.correction_input(correction_input),
        .host_ready(host_ready),.host_done(host_done),.host_rejected(host_rejected),.fault(fault),
        .published_regs(published_regs),.memory_frame(memory_frame),.confirmed_next(confirmed_next),
        .retained_floor(retained_floor),.allocated_pages(allocated_pages),
        .confirm_valid(confirm_valid),.confirm_frame(confirm_frame),.confirm_ready(confirm_ready),
        .confirm_done(confirm_done),.confirm_rejected(confirm_rejected),.render_start(render_start),
        .play_ready(play_ready),.render_allowed(render_allowed),.render_ready(render_ready),
        .event_valid(event_valid),.event_kind(event_kind),.event_frame(event_frame),
        .sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),.sample_frame(sample_frame),
        .sample_index(sample_index),.active_video(active_video),.image_valid(image_valid),
        .pixel_x(pixel_x),.pixel_y(pixel_y),.display_tag(display_tag),.display_pixel(display_pixel));
    always #5 clk=~clk;
    always #7 independent_clk=~independent_clk;
    reg[255:0] oracle_regs[0:7];
    reg[1:0] oracle_masks[0:7];
    reg[31:0] oracle_ram[0:2*WORDS-1];
    reg[31:0] expected_frames[0:15];
    reg expected_kind[0:15];
    integer event_total=0,events=0,samples=0,frames=0,old_frames=0,new_frames=0,checked_pixels=0;
    integer command_count=0,host_rejects=0,confirm_rejects=0,checked_words=0,register_checks=0;
    integer i,k,rc,mask,reference_file,capture,sample_file,cycles=0,index=0,expected_sample;
    integer display_count=0,display_frame=-1;
    reg[4095:0] ref_path,capture_path,pcm_path;
    reg captured=0,capturing=0;
    always @(negedge clk)begin cycles=cycles+1;play_ready=cycles%4!=0;end

    function automatic [7:0] expected_pixel(input[255:0] s,input integer x,y);
        integer sx,sy,a,b;
        begin
            sx=16+32'(s[166:160]);sy=32+32'(s[101:96]);a=32'(s[198:192]);b=32'(s[166:160]);
            if(x>=sx-1&&x<=sx+1&&y>=sy-1&&y<=sy+1)expected_pixel=4;
            else if(x>=sx-4&&x<=sx+4&&y>=sy-4&&y<=sy+4)expected_pixel=2;
            else if(y>=15&&y<22&&x>=10&&x-10<b)expected_pixel=3;
            else if(y>=5&&y<12&&x>=10&&x-10<a)expected_pixel=2;
            else if(x==0||y==0||x==159||y==119||y==25||y==101)expected_pixel=5;
            else if(x%16==0||y%16==0)expected_pixel=1;
            else expected_pixel=0;
        end
    endfunction
    always @(posedge clk)if(!reset)begin
        if(dut.gate_done&&dut.gate_rejected&&!dut.bridge.confirm_running)$fatal(1,"speculative audio insertion rejected unexpectedly");
        if(event_valid&&event_ready)begin
            if(events>=event_total||event_frame!==expected_frames[events]||event_kind!==expected_kind[events])
                $fatal(1,"unconfirmed or incorrect audio event %d at frame %d",events,event_frame);
            events=events+1;
        end
        if(sample_valid&&play_ready)begin
            index=samples%128;expected_sample=4096-32*index;
            if((index/(sample_kind?8:4))%2)expected_sample=-expected_sample;
            if(samples/128>=event_total||sample_frame!==expected_frames[samples/128]||
                sample_kind!==expected_kind[samples/128]||sample_index!=index||$signed(sample)!=expected_sample)
                $fatal(1,"unexpected output sample");
            $fdisplay(sample_file,"%d",$signed(sample));samples=samples+1;
        end
    end
    always @(posedge display_clk)begin
        #1;
        if(!reset&&active_video&&image_valid)begin
            if(display_tag!=4&&display_tag!=8)$fatal(1,"unconfirmed video tag %d",display_tag);
            if(pixel_x==0&&pixel_y==0)begin
                if(display_count!=0)$fatal(1,"partial display");
                display_frame=display_tag;
                capturing=display_tag==8&&!captured;
                if(capturing)begin capture=$fopen(capture_path,"w");if(!capture)$fatal(1,"capture open");$fdisplay(capture,"P3\n160 120\n255");end
            end
            if(display_frame!=display_tag||pixel_x!=display_count%160||pixel_y!=display_count/160||
                display_pixel!==expected_pixel(oracle_regs[display_tag-1],pixel_x,pixel_y))
                $fatal(1,"video tag or pixel mismatch");
            checked_pixels=checked_pixels+1;display_count=display_count+1;
            if(capturing)case(display_pixel)
                0:$fdisplay(capture,"11 22 37");
                1:$fdisplay(capture,"20 41 65");
                2:$fdisplay(capture,"132 241 255");
                3:$fdisplay(capture,"251 183 123");
                4:$fdisplay(capture,"240 247 252");
                5:$fdisplay(capture,"83 109 133");
                default:$fatal(1,"invalid palette");
            endcase
            if(display_count==19200)begin
                frames=frames+1;display_count=0;
                if(display_tag==4)old_frames=old_frames+1;else new_frames=new_frames+1;
                if(capturing)begin $fclose(capture);capturing=0;captured=1;end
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
    task automatic compare_barrier(input integer f);
        begin
            if(published_regs!==oracle_regs[f-1]||memory_frame!=f)$fatal(1,"register state diverged");
            register_checks=register_checks+1;
            for(k=0;k<WORDS;k=k+1)begin
                if(dut.mem.ram[k]!==oracle_ram[(f/4-1)*WORDS+k])$fatal(1,"memory mismatch at %d word %d",f,k);
                checked_words=checked_words+1;
            end
        end
    endtask
    task automatic present;
        begin
            wait(render_ready);
            @(negedge clk);if(!render_allowed)$fatal(1,"confirmed image unavailable");
            render_start=1;@(posedge clk);#1;@(negedge clk);render_start=0;
        end
    endtask
    initial begin
        if(!$value$plusargs("reference=%s",ref_path)||!$value$plusargs("capture=%s",capture_path)||!$value$plusargs("pcm=%s",pcm_path))$fatal(1,"missing paths");
        reference_file=$fopen(ref_path,"r");sample_file=$fopen(pcm_path,"w");
        if(!reference_file||!sample_file)$fatal(1,"file failed");
        for(i=0;i<8;i=i+1)begin
            rc=$fscanf(reference_file,"%h %d\n",oracle_regs[i],mask);
            if(rc!=2)$fatal(1,"bad oracle");
            oracle_masks[i]=mask[1:0];
            for(k=0;k<2;k=k+1)if(oracle_masks[i][k])begin
                expected_frames[event_total]=i;expected_kind[event_total]=k[0];event_total=event_total+1;
            end
        end
        for(i=0;i<2*WORDS;i=i+1)begin rc=$fscanf(reference_file,"%h\n",oracle_ram[i]);if(rc!=1)$fatal(1,"missing oracle RAM");end
        $fclose(reference_file);
        repeat(3)@(negedge clk);
        system_reset=0;
        wait(boot_ready);
        @(negedge clk);
        for(i=0;i<WORDS;i=i+1)
            if(dut.mem.ram[i]!==32'(i)*32'h9e3779b9)$fatal(1,"boot memory mismatch");
        $display("PASS: %0d boot-initialized words, no testbench memory writes",WORDS);
        // Predict the remote controller for four frames; then correct.
        host_command(1,0,0,0,0,0,0);host_command(1,0,0,0,0,0,0);
        host_command(1,3,0,0,0,0,0);host_command(1,0,0,0,0,0,0);
        if(render_allowed||events!=0)$fatal(1,"speculative output released");
        // Try to request a render while the logical frame is unconfirmed.
        @(negedge clk);render_start=1;@(posedge clk);#1;
        if(!render_ready||dut.begin_valid||image_valid)$fatal(1,"speculative image accepted");
        @(negedge clk);render_start=0;
        host_command(1,0,0,0,0,0,1); // bounded unconfirmed window
        host_command(2,0,0,0,0,1,0);host_command(2,0,0,1,1,2,0);host_command(2,0,0,2,1,1,0);
        compare_barrier(4);
        confirm(1,1);for(i=0;i<4;i=i+1)confirm(i,0);
        present();
        // Execute the next speculative batch while the first confirmed image renders.
        host_command(1,2,0,0,0,0,0);host_command(1,1,0,0,0,0,0);
        host_command(1,0,0,0,0,0,0);host_command(1,2,2,0,0,0,0);
        host_command(2,0,0,2,0,3,1); // would cross already-confirmed output boundary
        host_command(2,0,0,4,1,1,0);host_command(2,0,0,6,1,3,0);
        compare_barrier(8);
        for(i=4;i<8;i=i+1)confirm(i,0);
        confirm(7,1); // confirmed duplicate
        wait(old_frames>=2);
        present();
        wait(new_frames>=2&&!sample_valid&&events==event_total);
        @(negedge display_clk);#1;
        if(!captured||samples!=event_total*128||confirmed_next!=8)$fatal(1,"missing output");
        $fclose(sample_file);
        $display("PASS: %0d host commands (%0d rejected), %0d confirmation rejects, %0d registers, %0d RAM words",
            command_count,host_rejects,confirm_rejects,register_checks,checked_words);
        $display("OUTPUT: %0d rasters, %0d exact pixels, %0d confirmed events, %0d PCM samples; no speculative outputs",
            frames,checked_pixels,events,samples);
        if(peak_pages!=4||retirements<1||retained_floor!=4)$fatal(1,"pool admission or confirmed retirement not exercised");
        $display("POOL: peak %0d pages, %0d confirmed-floor retirements; 512-byte history bound",peak_pages,retirements);
        $finish;
    end
    initial begin #100000000;$fatal(1,"timeout");end
endmodule
