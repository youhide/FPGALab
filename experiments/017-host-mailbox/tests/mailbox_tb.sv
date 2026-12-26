`timescale 1ns/1ps
// Issue every console command through the public word-addressed mailbox bus.
// Hierarchical access is used only to audit the underlying RTL, never to drive it.
module mailbox_tb;
    localparam WORDS=4096;
    reg clk=0,system_reset=1,bus_valid=0,bus_write=0,bus_rsp_ready=0,play_ready=0;
    reg[5:0] bus_addr=0;
    reg[31:0] bus_wdata=0;
    wire bus_ready,bus_rsp_valid,bus_rsp_error;
    wire[31:0] bus_rdata;
    wire display_clk=clk;
    wire boot_ready=dut.boot_ready;
    wire reset=system_reset||!boot_ready;
    wire render_allowed=dut.render_allowed;
    wire render_ready=dut.render_ready;
    wire event_valid=dut.event_valid;
    wire event_ready=dut.console.event_ready;
    wire event_kind=dut.event_kind;
    wire[31:0] event_frame=dut.event_frame;
    wire[31:0] memory_frame=dut.memory_frame;
    wire[31:0] confirmed_next=dut.confirmed_next;
    wire[255:0] published_regs=dut.published_regs;
    wire sample_valid,sample_kind,active_video,image_valid;
    wire signed[15:0] sample;
    wire[31:0] sample_frame,display_tag;
    wire[6:0] sample_index;
    wire[15:0] pixel_x,pixel_y;
    wire[7:0] display_pixel;
    mailbox_console dut(.clk(clk),.display_clk(display_clk),.reset(system_reset),
        .bus_valid(bus_valid),.bus_write(bus_write),.bus_addr(bus_addr),.bus_wdata(bus_wdata),
        .bus_ready(bus_ready),.bus_rsp_valid(bus_rsp_valid),.bus_rsp_error(bus_rsp_error),.bus_rdata(bus_rdata),.bus_rsp_ready(bus_rsp_ready),
        .play_ready(play_ready),.sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),.sample_frame(sample_frame),.sample_index(sample_index),
        .active_video(active_video),.image_valid(image_valid),.pixel_x(pixel_x),.pixel_y(pixel_y),.display_tag(display_tag),.display_pixel(display_pixel));
    always #5 clk=~clk;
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
        if(dut.console.gate_done&&dut.console.gate_rejected&&!dut.console.bridge.confirm_running)$fatal(1,"speculative audio insertion rejected unexpectedly");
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
    integer bus_checks=0,bus_rejections=0,duplicates=0,completions=0,first_busy_checks=0;
    reg[31:0] seq=0,last_status=0,bus_result=0;
    task automatic bus(input bit write,input[5:0] address,input[31:0] value,input bit expected_error,output reg[31:0] result);
        integer j;
        begin
            @(negedge clk);if(!bus_ready)$fatal(1,"bus not ready");
            bus_valid=1;bus_write=write;bus_addr=address;bus_wdata=value;
            @(posedge clk);#1;
            if(!bus_rsp_valid||bus_rsp_error!==expected_error)$fatal(1,"bus result address=%d value=%h error=%b expected=%b",address,value,bus_rsp_error,expected_error);
            result=bus_rdata;
            @(negedge clk);bus_valid=0;
            for(j=0;j<3;j=j+1)begin
                @(posedge clk);#1;if(!bus_rsp_valid||bus_ready||bus_rdata!==result||bus_rsp_error!==expected_error)$fatal(1,"unheld response");
            end
            @(negedge clk);bus_rsp_ready=1;
            @(posedge clk);#1;if(bus_rsp_valid)$fatal(1,"response not retired");
            @(negedge clk);bus_rsp_ready=0;
            bus_checks=bus_checks+1;if(expected_error)bus_rejections=bus_rejections+1;
        end
    endtask
    task automatic wr(input[5:0] address,input[31:0] value,input bit error_expected);
        reg[31:0] ignored;
        begin bus(1,address,value,error_expected,ignored);end
    endtask
    task automatic rd(input[5:0] address,output reg[31:0] data);
        begin bus(0,address,0,0,data);end
    endtask
    task automatic command(input[31:0] opcode,arg,target,input[7:0] expected_code);
        integer ticks,j;
        reg[31:0] value;
        reg[255:0] snapshot;
        begin
            wr(3,opcode,0);wr(4,arg,0);wr(5,target,0);
            wr(6,seq,0);wr(6,seq,0);duplicates=duplicates+1;
            if(completions==0)begin
                rd(0,value);if(!value[0])$fatal(1,"first command failed to exercise busy");
                wr(4,32'hffffffff,1);wr(6,seq+1,1);first_busy_checks=2;
            end
            rd(0,value);ticks=0;
            while(value[0])begin
                rd(0,value);ticks=ticks+1;if(ticks>20000)$fatal(1,"command timeout");
            end
            if(!value[2]||value[15:8]!==expected_code)$fatal(1,"command code %d expected %d seq %d",value[15:8],expected_code,seq);
            rd(2,value);if(value!==seq)$fatal(1,"completion sequence");
            rd(1,value);if(value!==seq+1)$fatal(1,"expected sequence");
            for(j=0;j<8;j=j+1)begin
                rd(6'(8+j),value);snapshot[j*32+:32]=value;
            end
            if(snapshot!==published_regs)$fatal(1,"incoherent latched state");
            rd(7,value);if(value!==confirmed_next)$fatal(1,"confirmed frontier mismatch");
            wr(6,seq,0);duplicates=duplicates+1;
            rd(1,value);if(value!==seq+1)$fatal(1,"duplicate executed");
            seq=seq+1;completions=completions+1;
        end
    endtask
    task automatic host_command(input[1:0] operation,a,b,input[31:0] target,input player,input[1:0] buttons,input fail_expected);
        begin
            if(operation==1)command(1,{28'd0,b,a},0,fail_expected?8'd1:8'd0);
            else command(2,{29'd0,player,buttons},target,fail_expected?8'd1:8'd0);
            command_count=command_count+1;if(fail_expected)host_rejects=host_rejects+1;
        end
    endtask
    task automatic confirm(input[31:0] f,input fail_expected);
        begin command(3,0,f,fail_expected?8'd1:8'd0);
            if(fail_expected)confirm_rejects=confirm_rejects+1;
        end
    endtask
    task automatic compare_barrier(input integer f);
        begin
            if(published_regs!==oracle_regs[f-1]||memory_frame!=f)$fatal(1,"register state diverged");
            register_checks=register_checks+1;
            for(k=0;k<WORDS;k=k+1)begin
                if(dut.console.mem.ram[k]!==oracle_ram[(f/4-1)*WORDS+k])$fatal(1,"memory mismatch at %d word %d",f,k);
                checked_words=checked_words+1;
            end
        end
    endtask
    task automatic present;
        begin command(4,0,0,0);end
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
        wr(3,1,0);wr(6,0,1);rd(1,bus_result);if(bus_result!=0)$fatal(1,"boot consumed sequence");
        wait(boot_ready);
        @(negedge clk);
        for(i=0;i<WORDS;i=i+1)
            if(dut.console.mem.ram[i]!==32'(i)*32'h9e3779b9)$fatal(1,"boot memory mismatch");
        $display("PASS: %0d boot-initialized words, no testbench memory writes",WORDS);
        // Predict the remote controller for four frames; then correct.
        host_command(1,0,0,0,0,0,0);host_command(1,0,0,0,0,0,0);
        host_command(1,3,0,0,0,0,0);host_command(1,0,0,0,0,0,0);
        if(render_allowed||events!=0)$fatal(1,"speculative output released");
        // Try to request a render while the logical frame is unconfirmed.
        command(4,0,0,4);
        if(!render_ready||dut.console.begin_valid||image_valid)$fatal(1,"speculative image accepted");
        command(1,32'h10,0,3); // malformed reserved input bits
        command(99,0,0,3); // unsupported operation
        wr(6,seq+3,1);wr(1,0,1);bus(0,63,0,1,bus_result);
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
        // Reset an accepted, in-flight operation and verify sequence restart.
        wr(3,1,0);wr(4,0,0);wr(5,0,0);wr(6,seq,0);
        @(negedge clk);if(!dut.mailbox.busy)$fatal(1,"reset must interrupt active command");system_reset=1;
        repeat(3)@(negedge clk);system_reset=0;
        rd(1,bus_result);if(bus_result!=0)$fatal(1,"sequence not reset");
        rd(0,bus_result);if(bus_result[2:0]!=0)$fatal(1,"stale completion after reset");
        wait(boot_ready);
        rd(0,bus_result);if(bus_result[2:0]!=3'b010)$fatal(1,"boot status");
        if(first_busy_checks!=2)$fatal(1,"missing busy checks");
        $display("MAILBOX: %0d bus transactions, %0d bus rejections, %0d command completions, %0d duplicate doorbells; in-flight reset passed",bus_checks,bus_rejections,completions,duplicates);
        $finish;
    end
    initial begin #100000000;$fatal(1,"timeout");end
endmodule
