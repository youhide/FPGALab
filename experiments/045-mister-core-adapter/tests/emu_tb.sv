`timescale 1ns/1ps
module emu_tb;
    reg clock=0,reset=1;
    reg io_enable=0,fp_enable=0,io_strobe=0;
    reg[15:0] host_word=0;
    wire[45:0] hps_bus;
    assign hps_bus[31:16]=host_word;
    assign hps_bus[35:33]={fp_enable,io_enable,io_strobe};
    wire video_clk,ce,hs,vs,de,led,ddram_rd,ddram_we,sdram_clk,sd_clk;
    wire[12:0] arx,ary;
    wire[7:0] r,g,b;
    wire[15:0] al,ar,sdram_dq;
    wire[1:0] buttons;
    wire[6:0] user_out;
    emu dut(.CLK_50M(clock),.RESET(reset),.HPS_BUS(hps_bus),
        .CLK_VIDEO(video_clk),.CE_PIXEL(ce),.VGA_HS(hs),.VGA_VS(vs),.VGA_DE(de),
        .VGA_R(r),.VGA_G(g),.VGA_B(b),.LED_USER(led),.VIDEO_ARX(arx),.VIDEO_ARY(ary),
        .AUDIO_L(al),.AUDIO_R(ar),.BUTTONS(buttons),.DDRAM_RD(ddram_rd),.DDRAM_WE(ddram_we),
        .SDRAM_CLK(sdram_clk),.SDRAM_DQ(sdram_dq),.SD_SCK(sd_clk),.USER_OUT(user_out));
    wire reset_n=!dut.core_reset;
    always #10 clock=~clock;
    integer segments=0,operations=0,pixels=0,samples=0,mux_checks=0;
    integer rc,h,mask,k,expected_sample;
    reg[255:0] expected_state,actual_state;
    reg[4095:0] path;
    reg[31:0] result;
    reg[15:0] normal_reply;
    reg capture=0;
    integer capture_file=0;reg[4095:0] capture_path;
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
    always @(posedge clock)if(reset_n&&dut.sample_valid&&dut.pcm_ready)begin
        k=samples%128;
        expected_sample=4096-32*k;
        if((k/(dut.sample_kind?8:4))%2)expected_sample=-expected_sample;
        if(dut.sample_frame!=0||dut.sample_index!=k||!mask[dut.sample_kind]||$signed(dut.sample)!=expected_sample)
            $fatal(1,"PCM mismatch");
        if(mask==3 && dut.sample_kind!= (samples/128!=0))$fatal(1,"PCM event order");
        samples=samples+1;
    end
    always @(posedge clock)if(reset_n&&ce)begin
        if(dut.active_video!==(dut.x<640&&dut.y<480)||
           dut.negative_hs!==(!(dut.x>=656&&dut.x<752))||
           dut.negative_vs!==(!(dut.y>=490&&dut.y<492)))$fatal(1,"sync geometry mismatch");
    end
    always @(posedge clock)if(reset_n&&ce&&dut.active_video&&dut.image_valid&&pixels<307200)begin
        if(!capture && dut.x==0&&dut.y==0)capture=1;
        if(capture)begin
            if(dut.display_tag!=1||dut.x!=pixels%640||dut.y!=pixels/640||
                dut.pixel!==expected_pixel(expected_state,dut.x/4,dut.y/4))$fatal(1,"pixel mismatch %0d",pixels);
            if(capture_file!=0)$fdisplay(capture_file,"%0d",dut.pixel);
            if({r,g,b}!==dut.rgb)$fatal(1,"RGB output mismatch");
            pixels=pixels+1;
        end
    end
    integer pcm_output_checks=0;
    reg signed [15:0] expected_pcm=0;
    always @(posedge clock)begin
        if(dut.core_reset)expected_pcm=0;
        else if(dut.pcm_ready)expected_pcm=dut.sample_valid?dut.sample:16'sd0;
        #1;
        if(al!==expected_pcm||ar!==expected_pcm)$fatal(1,"paced framework audio mismatch");
        pcm_output_checks=pcm_output_checks+1;
    end
    task automatic start;
        begin @(negedge clock);io_enable=1;fp_enable=0;end
    endtask
    task automatic finish;
        begin @(negedge clock);io_enable=0;io_strobe=0;@(negedge clock);end
    endtask
    task automatic word(input[15:0] data,output[15:0] reply);
        begin @(negedge clock);host_word=data;io_strobe=1;@(negedge clock);io_strobe=0;reply=hps_bus[15:0];end
    endtask
    task automatic observe(output[31:0] value);
        reg[15:0] lo,hi,dummy;
        begin start();word(16'hf6a2,dummy);word(0,lo);word(0,hi);finish();value={hi,lo};end
    endtask
    task automatic segment(input[2:0] kind,input[27:0] body,output[15:0] data);
        reg phase;reg[31:0] request,response;reg[15:0] status,dummy;
        integer ticks;
        begin
            observe(response);phase=!response[31];request={phase,kind,body};
            start();word(16'hf6a1,dummy);word(request[15:0],dummy);word(request[31:16],status);finish();
            if(status!=0)$fatal(1,"extension write rejected");
            observe(response);ticks=0;
            while(response[31]!==phase)begin observe(response);ticks=ticks+1;if(ticks>100)$fatal(1,"GP timeout");end
            if(response[30:16]!==0)$fatal(1,"GP status");
            data=response[15:0];segments=segments+1;
        end
    endtask
    task automatic mmio_write(input[5:0] addr,input[31:0] data);
        reg[15:0] unused;
        begin segment(1,{6'd0,addr,data[15:0]},unused);segment(2,{12'd0,data[31:16]},unused);operations=operations+1;end
    endtask
    task automatic mmio_read(input[5:0] addr,output[31:0] data);
        reg[15:0] lo,hi;
        begin segment(0,{22'd0,addr},lo);segment(3,0,hi);data={hi,lo};operations=operations+1;end
    endtask
    task automatic execute(input[31:0] opcode,argument,target,seq);
        integer ticks;
        reg[31:0] status,completed;
        begin
            mmio_write(3,opcode);mmio_write(4,argument);mmio_write(5,target);mmio_write(6,seq);
            mmio_read(0,status);ticks=0;
            while(status[0])begin mmio_read(0,status);ticks=ticks+1;if(ticks>2000)$fatal(1,"command timeout");end
            if(status[15:8]!=0||!status[2])$fatal(1,"mailbox command rejected");
            mmio_read(2,completed);if(completed!=seq)$fatal(1,"sequence mismatch");
        end
    endtask
    integer i,j;
    initial begin
        if(!$value$plusargs("reference=%s",path))$fatal(1,"missing reference");
        if($value$plusargs("capture=%s",capture_path))begin capture_file=$fopen(capture_path,"w");if(!capture_file)$fatal(1,"capture open");end
        h=$fopen(path,"r");rc=$fscanf(h,"%h %d\n",expected_state,mask);if(rc!=2)$fatal(1,"bad oracle");$fclose(h);
        repeat(4)@(negedge clock);
`ifdef ACTUAL_HPS
        // Initialize ordinary framework config and status through its real
        // public transactions, while the lab core remains reset.
        start();word(16'h0001,normal_reply);word(0,normal_reply);finish();
        start();word(16'h001e,normal_reply);
        for(i=0;i<8;i=i+1)word(0,normal_reply);
        finish();
`endif
        reset=0;repeat(4500)@(negedge clock);
        // Ordinary framework commands must still see the stub's ordinary return.
        start();word(16'h0001,normal_reply);
`ifdef ACTUAL_HPS
        if(normal_reply!=0)$fatal(1,"ordinary HPS protocol overridden");
        word(0,normal_reply);
`else
        if(normal_reply!=16'hbeef)$fatal(1,"ordinary HPS protocol overridden");
`endif
        finish();
        mmio_read(0,result);if(!result[1])$fatal(1,"boot not ready");
        execute(1,1,0,0);
        for(i=0;i<8;i=i+1)begin mmio_read(6'(8+i),result);actual_state[i*32+:32]=result;end
        if(actual_state!==expected_state)$fatal(1,"register snapshot wrong");
        execute(3,0,0,1);execute(4,0,0,2);
        for(j=0;j<128;j=j+1)begin
            repeat(67)@(negedge clock);
            if(video_clk!==clock||hs!==~dut.negative_hs||vs!==~dut.negative_vs||
                de!==dut.active_video||arx!=4||ary!=3||al!==ar||buttons!=0||ddram_rd!=0||ddram_we!=0||
                sdram_clk!==1'bz||sdram_dq!==16'bz||sd_clk!==1'bz||user_out!==7'h7f)$fatal(1,"framework port mismatch");
`ifdef MISTER_FB
            if(dut.FB_EN!==0||dut.FB_FORCE_BLANK!==0)$fatal(1,"unused FB active");
`endif
`ifdef MISTER_DUAL_SDRAM
            if(dut.SDRAM2_CLK!==1'bz||dut.SDRAM2_DQ!==16'bz)$fatal(1,"secondary RAM active");
`endif
            mux_checks=mux_checks+1;
        end
        wait(pixels==307200);
        if(samples!=128*((mask&1)+((mask>>1)&1)) || segments!=operations*2)$fatal(1,"output counts");
        $display("PASS: MiSTer extension behavioral wrapper, %0d GP segments, %0d bus operations, 8 exact register words, %0d pixels, %0d PCM samples, %0d framework port checks, %0d paced audio output checks",segments,operations,pixels,samples,mux_checks,pcm_output_checks);
        if(capture_file!=0)$fclose(capture_file);
        $finish;
    end
    initial begin #100000000;$fatal(1,"timeout");end
endmodule
