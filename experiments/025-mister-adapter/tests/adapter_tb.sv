`timescale 1ns/1ps
module adapter_tb;
    reg clk=0,reset=1;
    wire[45:0] hps_bus;
    wire video_clk,ce,hs,vs,de,led;
    wire[12:0] arx,ary;
    wire[7:0] r,g,b;
    wire[15:0] al,ar;
    wire[1:0] buttons;
    wire ddram_rd,ddram_we,sdram_clk,sd_clk;
    wire[15:0] sdram_dq;
    wire[6:0] user_out;
    emu dut(.CLK_50M(clk),.RESET(reset),.HPS_BUS(hps_bus),
        .CLK_VIDEO(video_clk),.CE_PIXEL(ce),.VGA_HS(hs),.VGA_VS(vs),.VGA_DE(de),
        .VGA_R(r),.VGA_G(g),.VGA_B(b),.LED_USER(led),.VIDEO_ARX(arx),.VIDEO_ARY(ary),
        .AUDIO_L(al),.AUDIO_R(ar),.BUTTONS(buttons),.DDRAM_RD(ddram_rd),.DDRAM_WE(ddram_we),
        .SDRAM_CLK(sdram_clk),.SDRAM_DQ(sdram_dq),.SD_SCK(sd_clk),.USER_OUT(user_out));
    always #10 clk=~clk;
    integer checks=0;
    always @(negedge clk)if(!reset&&!dut.video_reset)begin
        if(video_clk!==clk||hs!==~dut.negative_hs||vs!==~dut.negative_vs||
            de!==(dut.x<640&&dut.y<480)||arx!=4||ary!=3)$fatal(1,"framework video interface");
        if(al!==0||ar!==0||buttons!==0||ddram_rd!==0||ddram_we!==0||sdram_clk!==1'bz||
            sdram_dq!==16'bz||sd_clk!==1'bz||user_out!==7'h7f)$fatal(1,"unused interface driven");
`ifdef MISTER_FB
        if(dut.FB_EN!==0||dut.FB_FORCE_BLANK!==0)$fatal(1,"framebuffer improperly enabled");
`endif
`ifdef MISTER_DUAL_SDRAM
        if(dut.SDRAM2_CLK!==1'bz||dut.SDRAM2_DQ!==16'bz)$fatal(1,"secondary RAM driven");
`endif
        checks=checks+1;
    end
    initial begin
        repeat(4)@(negedge clk);reset=0;
        wait(led);#1;
        if(dut.checked_count!=196||dut.restore_count!=24||dut.rejection_count!=12||
            dut.observed!==128'h000000000000010314102606000000a0)$fatal(1,"first hardware-facing verdict");
        // The HPS menu reset restarts only the diagnostic, not raster timing.
        wait(dut.y==3&&dut.x>=100);@(negedge clk);
        dut.framework_io.status[0]=1;
        repeat(5)@(negedge clk);
        if(led||dut.y!=3||dut.x<100)$fatal(1,"menu reset interrupted video timing");
        dut.framework_io.status[0]=0;
        wait(led);#1;
        if(dut.checked_count!=196||dut.restore_count!=24||dut.rejection_count!=12||dut.expected!==dut.observed)
            $fatal(1,"second verdict");
        wait(dut.x==700);@(negedge clk);if(hs!==1||de!==0)$fatal(1,"positive framework sync");
        $display("PASS: %0d adapter interface checks, two exact self-tests, menu reset with continuous video, inactive unused buses",checks);
        $finish;
    end
    initial begin #10000000;$fatal(1,"adapter timeout");end
endmodule
