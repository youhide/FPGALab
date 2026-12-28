`timescale 1ns/1ps
module emu_tb;
    reg clock=0,reset=1;
    reg io_enable=0,fp_enable=0,io_strobe=0;
    reg [15:0] host_word=0;
    wire [45:0] hps_bus;
    assign hps_bus[31:16]=host_word;
    assign hps_bus[35:33]={fp_enable,io_enable,io_strobe};
    wire video_clk,ce,hs,vs,de,led,ddram_rd,ddram_we,sdram_clk,sd_clk;
    wire [12:0] arx,ary;
    wire [7:0] r,g,b;
    wire [15:0] al,ar,sdram_dq;
    wire [1:0] buttons;
    wire [6:0] user_out;
    emu dut(.CLK_50M(clock),.RESET(reset),.HPS_BUS(hps_bus),
        .CLK_VIDEO(video_clk),.CE_PIXEL(ce),.VGA_HS(hs),.VGA_VS(vs),.VGA_DE(de),
        .VGA_R(r),.VGA_G(g),.VGA_B(b),.LED_USER(led),.VIDEO_ARX(arx),.VIDEO_ARY(ary),
        .AUDIO_L(al),.AUDIO_R(ar),.BUTTONS(buttons),.DDRAM_RD(ddram_rd),.DDRAM_WE(ddram_we),
        .SDRAM_CLK(sdram_clk),.SDRAM_DQ(sdram_dq),.SD_SCK(sd_clk),.USER_OUT(user_out));
    wire bad_pass,bad_fail;
    wire [15:0] b_commands,b_corrections,b_rejections,b_publications;
    wire [159:0] b_observed,b_expected;
    probe816_board #(.BAD_ORACLE(1)) bad(clock,~dut.core_reset,bad_pass,bad_fail,
        b_commands,b_corrections,b_rejections,b_publications,b_observed,b_expected);
    always #10 clock=~clock;
    integer checks=0,cycles=0,run=0,decimal_checks=0;
    integer frame_pixels=0,frame_clocks=0,frame_active=0,frame_hs=0,frame_vs=0;
    integer fh=0;string capture_path;
    reg full_frame=0,capturing=0,captured=0;
    localparam [159:0] FINAL=160'h400400008000200001ffaf06002235bf00000022;
    always @(posedge clock)begin
        if(dut.core_reset)decimal_checks<=0;
        else if(dut.diagnostic.dut.core.cpu_done&&dut.diagnostic.dut.core.cpu.opcode==8'h69&&
                dut.diagnostic.dut.core.checkpoint[115])begin
            if(dut.diagnostic.dut.core.checkpoint[15:0]!==16'h2000)$fatal(1,"decimal address");
            decimal_checks<=decimal_checks+1;
        end
        if(!reset&&!dut.video_reset)begin
            if(video_clk!==clock||arx!==13'd4||ary!==13'd3||al!==0||ar!==0||buttons!==0||
                ddram_rd!==0||ddram_we!==0||sdram_clk!==1'bz||sdram_dq!==16'bz||
                sd_clk!==1'bz||user_out!==7'h7f||dut.ADC_BUS!==4'bz)
                $fatal(1,"unexpected board interface value");
            if(dut.DDRAM_CLK!==0||dut.DDRAM_BURSTCNT!==0||dut.DDRAM_ADDR!==0||
               dut.DDRAM_DIN!==0||dut.DDRAM_BE!==0||dut.SD_MOSI!==1'bz||dut.SD_CS!==1'bz||
               dut.SDRAM_A!==13'bz||dut.SDRAM_BA!==2'bz||dut.SDRAM_CKE!==1'bz||
               dut.SDRAM_DQML!==1'bz||dut.SDRAM_DQMH!==1'bz||dut.SDRAM_nWE!==1'bz||
               dut.SDRAM_nCAS!==1'bz||dut.SDRAM_nRAS!==1'bz||dut.SDRAM_nCS!==1'bz)
                $fatal(1,"unused memory/SD signals active");
`ifdef MISTER_FB
            if(dut.FB_EN!==0||dut.FB_FORMAT!==0||dut.FB_WIDTH!==0||dut.FB_HEIGHT!==0||
                dut.FB_BASE!==0||dut.FB_STRIDE!==0||dut.FB_FORCE_BLANK!==0)
                $fatal(1,"FB unexpectedly enabled");
`endif
`ifdef MISTER_FB_PALETTE
            if(dut.FB_PAL_CLK!==0||dut.FB_PAL_ADDR!==0||dut.FB_PAL_DOUT!==0||dut.FB_PAL_WR!==0)
                $fatal(1,"FB palette unexpectedly enabled");
`endif
`ifdef MISTER_DUAL_SDRAM
            if(dut.SDRAM2_CLK!==1'bz||dut.SDRAM2_DQ!==16'bz||dut.SDRAM2_A!==13'bz||
                dut.SDRAM2_BA!==2'bz||dut.SDRAM2_nWE!==1'bz||dut.SDRAM2_nCAS!==1'bz||
                dut.SDRAM2_nRAS!==1'bz||dut.SDRAM2_nCS!==1'bz)$fatal(1,"second SDRAM driven");
`endif
            checks=checks+1;
            if(ce)begin
                if(de!==(dut.x<640&&dut.y<480)||hs!==(dut.x>=656&&dut.x<752)||
                    vs!==(dut.y>=490&&dut.y<492))$fatal(1,"raster geometry mismatch");
                if(!de&&{r,g,b}!==24'b0)$fatal(1,"visible blanking pixel");
                if(full_frame&&run==2&&dut.video.snap_pass&&!captured)begin
                    if(!capturing&&dut.x==0&&dut.y==0)capturing=1;
                    if(capturing)begin
                        if(dut.x!==10'(frame_pixels%800)||dut.y!==10'(frame_pixels/800))$fatal(1,"pixel order");
                        if(dut.video.snap_commands!==74||dut.video.snap_corrections!==32||
                           dut.video.snap_rejections!==8||dut.video.snap_publications!==66||
                           dut.video.snap_observed!==FINAL||dut.video.snap_expected!==FINAL)
                            $fatal(1,"unstable or wrong frame telemetry");
                        frame_pixels=frame_pixels+1;
                        if(hs)frame_hs=frame_hs+1;
                        if(vs)frame_vs=frame_vs+1;
                        if(de)begin
                            frame_active=frame_active+1;
                            if(fh)$fwrite(fh,"%c%c%c",r,g,b);
                        end
                        if(frame_pixels==420000)begin
                            capturing=0;captured=1;
                            if(frame_active!=307200||frame_hs!=50400||frame_vs!=1600||frame_clocks!=839998)
                                $fatal(1,"frame geometry counts");
                            if(fh)$fclose(fh);
                        end
                    end
                end
            end
            if(capturing)frame_clocks=frame_clocks+1;
        end
    end
    task automatic start;begin @(negedge clock);io_enable=1;fp_enable=0;end endtask
    task automatic finish;begin @(negedge clock);io_enable=0;io_strobe=0;@(negedge clock);end endtask
    task automatic word(input[15:0] data,output[15:0] reply);
        begin @(negedge clock);host_word=data;io_strobe=1;@(negedge clock);io_strobe=0;reply=hps_bus[15:0];end
    endtask
    task automatic menu_reset(input logic value);
        reg [15:0] reply;
        begin
`ifdef ACTUAL_HPS
            start();word(16'h001e,reply);word({15'b0,value},reply);
            for(integer k=1;k<8;k=k+1)word(0,reply);
            finish();
`else
            @(negedge clock);dut.framework_io.status[0]=value;
`endif
        end
    endtask
    task automatic verdict;
        integer elapsed;
        begin
            elapsed=0;
            while(!led)begin
                @(negedge clock);elapsed=elapsed+1;
                if(dut.failed||bad_pass||elapsed>150000)$fatal(1,"diagnostic failure or timeout");
            end
            if(!bad_fail||bad_pass||dut.command_count!==74||dut.correction_count!==32||
               dut.rejection_count!==8||dut.publication_count!==66||decimal_checks!=114||
               dut.observed_state!==FINAL||dut.expected_state!==FINAL||
               dut.diagnostic.dut.mem.ram[2048]!==32'hbbcdcb00||
               dut.diagnostic.dut.mem.ram[2049]!==32'h5a05200c||
               dut.diagnostic.dut.mem.ram[2050]!==32'hf83cbbd2||
               dut.diagnostic.dut.mem.ram[2051]!==32'h967435bf||
               dut.diagnostic.dut.mem.ram[2052]!==32'h34abaf06)
                $fatal(1,"verdict/count/state/RAM mismatch %h %h",dut.observed_state,dut.expected_state);
            $display("PASS physical-facing autonomous diagnostic %0d: %0d clocks until LED, %0d decimal checks, 74 commands, 32 corrections, 8 refusals, 66 publications; bad oracle rejected",run,elapsed,decimal_checks);
        end
    endtask
    reg [15:0] ordinary;
    localparam CONF_EXPECTED={"FPGALab 65C816 Test;;","R[0],Run self-test;","V,v099"};
    localparam CONF_LENGTH=$bits(CONF_EXPECTED)/8;
    reg [9:0] old_x,old_y;integer old_linear,new_linear;
    initial begin
        full_frame=$test$plusargs("full_frame");
        if($value$plusargs("capture=%s",capture_path))begin
            full_frame=1;fh=$fopen(capture_path,"wb");if(!fh)$fatal(1,"capture open");
            $fwrite(fh,"P6\n640 480\n255\n");
        end
        repeat(4)@(negedge clock);
`ifdef ACTUAL_HPS
        // Actual HPS public standard config and reset status commands.
        start();word(16'h0001,ordinary);
        if(ordinary!==16'h0000)$fatal(1,"ordinary configuration reply unknown");
        word(0,ordinary);finish();
        menu_reset(0);
        // Read the complete actual menu string through the HPS protocol.
        // The unused EXT_BUS selector is explicitly deasserted and
        // cannot corrupt ordinary 16-bit HPS responses.
        start();word(16'h0014,ordinary);
        if(ordinary!==0)$fatal(1,"config command reply");
        for(integer i=0;i<CONF_LENGTH;i=i+1)begin
            word(0,ordinary);
            if(ordinary!=={8'b0,CONF_EXPECTED[(CONF_LENGTH-1-i)*8+:8]})$fatal(1,"config string byte %0d = %h",i,ordinary);
        end
        finish();
        start();word(16'h0032,ordinary);finish();
        if(ordinary!==0)$fatal(1,"absent gamma capability must return zero");
        // Former custom v3 opcodes must never acquire a response path.
        for(integer cmd=0;cmd<3;cmd=cmd+1)begin
            start();word(16'hf6a0+16'(cmd),ordinary);
            if(ordinary!==0)$fatal(1,"unexpected custom extension select");
            word(0,ordinary);if(ordinary!==0)$fatal(1,"unexpected custom extension data");
            finish();
        end
        $display("PASS actual HPS standard config string %0d bytes, gamma absent, three old extension commands inert",CONF_LENGTH);
`endif
        reset=0;run=1;verdict();
        old_x=dut.x;old_y=dut.y;old_linear=old_y*800+old_x;
        menu_reset(1);repeat(8)@(negedge clock);
        new_linear=dut.y*800+dut.x;
        if(led||dut.video.snap_pass||!dut.core_reset||new_linear<=old_linear||
           new_linear-old_linear>30)$fatal(1,"menu reset cleared verdict or interrupted raster");
        menu_reset(0);run=2;verdict();
        repeat(100)@(negedge clock);
        if(!led||bad_pass||!bad_fail)$fatal(1,"verdict not sticky");
        if(full_frame)begin
            wait(captured);
            $display("PASS full stable diagnostic frame: %0d raster pixels, %0d active pixels, positive HS=%0d VS=%0d samples; %0d clocks",frame_pixels,frame_active,frame_hs,frame_vs,frame_clocks);
        end
        $display("PASS %0d interface checks, standard menu reset without raster restart, no external memory/SD transactions",checks);
        $finish;
    end
    initial begin #120000000;$fatal(1,"timeout");end
endmodule
