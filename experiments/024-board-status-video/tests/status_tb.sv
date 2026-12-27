`timescale 1ns/1ps
module status_tb;
    reg clk=0,reset=1;
    wire ce,active,hs,vs,finished,passed,failed;
    wire bad_ce,bad_active,bad_hs,bad_vs,bad_finished,bad_passed,bad_failed;
    wire[23:0] rgb,bad_rgb;
    wire[9:0] x,y,bad_x,bad_y;
    status_top good(clk,reset,ce,active,hs,vs,rgb,x,y,finished,passed,failed);
    status_top #(.CORRUPT_INDEX(7)) bad(clk,reset,bad_ce,bad_active,bad_hs,bad_vs,bad_rgb,bad_x,bad_y,bad_finished,bad_passed,bad_failed);
    always #5 clk=~clk;
    integer fd_good,fd_bad,count=0,hs_count=0,vs_count=0,active_count=0,blank_count=0,different=0;
    integer display_checks=0;
    reg[4095:0] good_path,bad_path;
    initial begin
        if(!$value$plusargs("good=%s",good_path)||!$value$plusargs("bad=%s",bad_path))$fatal(1,"capture paths");
        repeat(3)@(negedge clk);reset=0;
        wait(finished&&bad_finished);#1;
        if(!passed||failed||!bad_failed||bad_passed)$fatal(1,"wrong verdict");
        // Wait for a fresh frame so the screen contains only the final verdict.
        wait(x==0&&y==0&&ce);@(negedge clk);
        fd_good=$fopen(good_path,"wb");fd_bad=$fopen(bad_path,"wb");
        if(!fd_good||!fd_bad)$fatal(1,"capture failed");
        $fwrite(fd_good,"P6\n640 480\n255\n");$fwrite(fd_bad,"P6\n640 480\n255\n");
        while(count<800*525)begin
            if(ce)begin
                if(!bad_ce||x!=bad_x||y!=bad_y||hs!=bad_hs||vs!=bad_vs||active!=bad_active)$fatal(1,"raster timing mismatch");
                if(x!=count%800||y!=count/800)$fatal(1,"nonconsecutive pixel x=%d y=%d count=%d",x,y,count);
                if(active)begin
                    $fwrite(fd_good,"%c%c%c",rgb[23:16],rgb[15:8],rgb[7:0]);
                    $fwrite(fd_bad,"%c%c%c",bad_rgb[23:16],bad_rgb[15:8],bad_rgb[7:0]);
                    active_count=active_count+1;if(rgb!=bad_rgb)different=different+1;
                    // Status rail, expected/observed text and backdrop colors.
                    if(x==437&&y==40)begin if(rgb!==24'h39d98a||bad_rgb!==24'hff6b76)$fatal(1,"wrong verdict color");display_checks=display_checks+1;end
                    if(x==0&&y==0)begin if(rgb!==24'h0b1423)$fatal(1,"wrong backdrop");display_checks=display_checks+1;end
                end else begin
                    if(rgb!==0||bad_rgb!==0)$fatal(1,"nonzero blanking pixels");blank_count=blank_count+1;
                end
                if(!hs)hs_count=hs_count+1;if(!vs)vs_count=vs_count+1;
                count=count+1;
            end
            @(negedge clk);
        end
        if(active_count!=307200||blank_count!=112800||hs_count!=96*525||vs_count!=2*800||different<2000||display_checks!=2)$fatal(1,"unexpected video metrics");
        $fclose(fd_good);$fclose(fd_bad);
        $display("PASS: %0d timed pixels; %0d active pixels per verdict; %0d blank pixels; %0d HS, %0d VS; %0d distinct verdict pixels",count,active_count,blank_count,hs_count,vs_count,different);
        $finish;
    end
    initial begin #30000000;$fatal(1,"video timeout");end
endmodule
