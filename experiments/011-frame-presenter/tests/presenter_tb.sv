`timescale 1ns/1ps
module presenter_tb;
    localparam W=160,H=120;
    reg source_clk=0,display_clk=0,source_reset=1,display_reset=1;
    reg start=0,abort=0,pause=0,cmd_valid=0,correction_player=0;
    reg[31:0] tag=0,correction_frame=0;
    reg[1:0] op=0,p1=0,p2=0,correction_input=0;
    wire cmd_ready,done,rejected,renderer_ready,begin_valid,begin_ready,pixel_valid,pixel_ready;
    wire[127:0] snapshot;
    wire[31:0] begin_tag,display_tag;
    wire[7:0] pixel_data,display_pixel;
    wire active_video,image_valid;
    wire[15:0] pixel_x,pixel_y;
    rally_rollback simulation(source_clk,source_reset,cmd_valid,op,p1,p2,correction_frame,
        correction_player,correction_input,cmd_ready,done,rejected,snapshot);
    rally_renderer renderer(source_clk,source_reset,start,abort,pause,snapshot,tag,renderer_ready,
        begin_valid,begin_tag,begin_ready,pixel_valid,pixel_data,pixel_ready);
    frame_presenter presenter(source_clk,source_reset,begin_valid,begin_tag,begin_ready,pixel_valid,pixel_data,pixel_ready,abort,
        display_clk,display_reset,active_video,image_valid,pixel_x,pixel_y,display_tag,display_pixel);
    always #5 source_clk=~source_clk;
    always #7 display_clk=~display_clk;

    reg[127:0] states[0:3];
    integer complete_frames=0,checked_pixels=0,aborted_pixels=0,tag1_frames=0,tag3_frames=0;
    integer pixel_count=0,active_tag=-1;
    integer capture;
    reg[4095:0] capture_path,before_path;
    reg captured=0,before_captured=0,capture_this=0;
    // Independent geometric expectation for each pixel of the latched snapshot.
    function automatic [7:0] expected_pixel(input[127:0] s,input integer x,y);
        integer bx,by,ly,ry;
        begin
            bx=32'(s[55:48]);by=32'(s[63:56]);ly=32'(s[39:32]);ry=32'(s[47:40]);
            if(x>=bx-1&&x<=bx+1&&y>=by-1&&y<=by+1)expected_pixel=4;
            else if(x>=4&&x<8&&y>=ly&&y-ly<24)expected_pixel=2;
            else if(x>=152&&x<156&&y>=ry&&y-ry<24)expected_pixel=3;
            else if(x==0||y==0||x==159||y==119||(x==80&&y%6<3))expected_pixel=5;
            else if(x%16==0||y%15==0)expected_pixel=1;
            else expected_pixel=0;
        end
    endfunction
    always @(posedge display_clk)begin
        #1;
        if(!display_reset&&active_video&&image_valid)begin
            if(display_tag!=1&&display_tag!=3)$fatal(1,"uncommitted frame displayed: %d",display_tag);
            if(pixel_x==0&&pixel_y==0)begin
                if(pixel_count!=0)$fatal(1,"raster length changed");
                active_tag=display_tag;
                capture_this=(display_tag==1&&!before_captured)||(display_tag==3&&!captured);
                if(capture_this)begin
                    capture=$fopen(display_tag==1?before_path:capture_path,"w");
                    if(!capture)$fatal(1,"capture failed");
                    $fdisplay(capture,"P3\n160 120\n255");
                end
            end
            if(active_tag!=display_tag||pixel_x!=pixel_count%W||pixel_y!=pixel_count/W)
                $fatal(1,"frame tore or raster coordinates changed");
            if(display_pixel!==expected_pixel(states[display_tag],pixel_x,pixel_y))
                $fatal(1,"incorrect pixel %d %d tag %d",pixel_x,pixel_y,display_tag);
            checked_pixels=checked_pixels+1;pixel_count=pixel_count+1;
            if(capture_this)begin
                case(display_pixel)
                    0:$fdisplay(capture,"11 22 37");
                    1:$fdisplay(capture,"20 41 65");
                    2:$fdisplay(capture,"132 241 255");
                    3:$fdisplay(capture,"251 183 123");
                    4:$fdisplay(capture,"240 247 252");
                    5:$fdisplay(capture,"83 109 133");
                    default:$fatal(1,"invalid palette");
                endcase
            end
            if(pixel_count==W*H)begin
                pixel_count=0;complete_frames=complete_frames+1;
                if(display_tag==1)tag1_frames=tag1_frames+1;
                if(display_tag==3)tag3_frames=tag3_frames+1;
                if(capture_this)begin
                    $fclose(capture);capture_this=0;
                    if(display_tag==1)before_captured=1;else captured=1;
                end
            end
        end else if(!display_reset&&active_video&&display_pixel!=0)$fatal(1,"uninitialized framebuffer leaked");
    end
    // Intentionally slow the producer sometimes, asynchronously to the raster.
    integer source_cycles=0;
    always @(negedge source_clk)begin source_cycles=source_cycles+1;pause=(source_cycles%5==0);end
    task automatic command(input[1:0] operation,a,b,input[31:0] frame,input player,input[1:0] value);
        integer cycles;
        begin
            @(negedge source_clk);if(!cmd_ready)$fatal(1,"rollback busy");
            cmd_valid=1;op=operation;p1=a;p2=b;correction_frame=frame;correction_player=player;correction_input=value;
            @(posedge source_clk);#1;cycles=1;
            while(!done)begin @(negedge source_clk);cmd_valid=0;@(posedge source_clk);#1;cycles=cycles+1;
                if(cycles>67)$fatal(1,"rollback timeout");end
            if(rejected)$fatal(1,"rollback command rejected");
            @(negedge source_clk);cmd_valid=0;
        end
    endtask
    task automatic render(input[31:0] id);
        begin @(negedge source_clk);if(!renderer_ready)$fatal(1,"renderer busy");states[id]=snapshot;
            tag=id;start=1;@(posedge source_clk);#1;@(negedge source_clk);start=0;end
    endtask
    integer n;
    initial begin
        if(!$value$plusargs("capture=%s",capture_path)||!$value$plusargs("before=%s",before_path))$fatal(1,"must provide capture paths");
        repeat(4)@(negedge source_clk);source_reset=0;display_reset=0;
        for(n=0;n<26;n=n+1)command(1,2,1,0,0,0);
        for(n=0;n<8;n=n+1)command(1,1,2,0,0,0);
        render(1);
        // Correct two actual inputs while the original state is still rendering.
        // Both images will represent logical frame 34, but different timelines.
        command(2,0,0,29,0,2);
        command(2,0,0,30,0,2);
        if(snapshot[31:0]!=states[1][31:0]||snapshot==states[1])$fatal(1,"correction did not change state");
        wait(tag1_frames>=2);
        render(2);
        // Incomplete image: abort before the frame can be handed off.
        repeat(1000)begin @(posedge source_clk);if(pixel_valid&&pixel_ready)aborted_pixels=aborted_pixels+1;end
        if(aborted_pixels==0||aborted_pixels>=W*H)$fatal(1,"aborted render not exercised");
        @(negedge source_clk);abort=1;@(posedge source_clk);#1;@(negedge source_clk);abort=0;
        // Actual corrected state from controller; tag 3 replaces tag 1 only
        // at a full raster boundary. The current image remains throughout.
        render(3);
        wait(tag3_frames>=3);
        @(negedge display_clk);#1;
        if(!captured||!before_captured)$fatal(1,"missing captures");
        $display("PASS: %0d complete rasters, %0d exact pixel comparisons, %0d aborted pixels never displayed",
            complete_frames,checked_pixels,aborted_pixels);
        $display("Frames before/after correction: %0d / %0d; captured confirmed RTL frame as PPM",tag1_frames,tag3_frames);
        $finish;
    end
    initial begin #100000000;$fatal(1,"simulation timeout");end
endmodule
