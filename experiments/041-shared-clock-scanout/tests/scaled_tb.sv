`timescale 1ns/1ps
module scaled_tb;
    reg clk=0,reset=1,begin_valid=0,pixel_valid=0,abort=0;
    reg[31:0] begin_tag=0;
    reg[7:0] pixel_data=0;
    wire begin_ready,pixel_ready,ce,active_video,hsync,vsync,image_valid;
    wire[9:0] x,y;
    wire[31:0] display_tag;
    wire[7:0] pixel;
    scaled_presenter dut(clk,reset,begin_valid,begin_tag,begin_ready,pixel_valid,pixel_data,pixel_ready,abort,
        ce,active_video,hsync,vsync,image_valid,x,y,display_tag,pixel);
    always #1 clk=~clk;
    integer expected_x=0,expected_y=0,valid_frames=0,active_count=0,blank_count=0,sync_h=0,sync_v=0,total_count=0;
    integer loops=0,last_valid_tag=0,expected_tag=0,tag1_frames=0,tag3_frames=0;
    reg old_ce=0;
    reg frame_has_image=0;
    integer capture_file=0;reg[4095:0] capture_path;
    function automatic[7:0] pattern(input integer xx,yy,tag);
        pattern=8'(((xx>>3)+(yy>>3)*3+tag*5)%16);
    endfunction
    always @(negedge clk)if(!reset)begin
        if(loops>0 && ce==old_ce)$fatal(1,"pixel CE cadence changed");
        old_ce=ce;loops=loops+1;
        if(ce)begin
            if(x!=expected_x||y!=expected_y)$fatal(1,"raster coordinate");
            if(active_video!==(x<640&&y<480)||hsync!==( !(x>=656&&x<752))||vsync!==( !(y>=490&&y<492)))$fatal(1,"sync/blank mismatch");
            if(x==0&&y==0)begin frame_has_image=image_valid;expected_tag=display_tag;if(image_valid&&display_tag!=1&&display_tag!=3)$fatal(1,"aborted tag visible");end
            if(image_valid!=frame_has_image||display_tag!=expected_tag)$fatal(1,"midframe tag change");
            if(image_valid&&active_video)begin
                if(pixel!==pattern(x/4,y/4,display_tag))$fatal(1,"scaled pixel mismatch at %0d,%0d tag=%0d",x,y,display_tag);
                active_count=active_count+1;
                if(capture_file!=0&&display_tag==3&&tag3_frames==0)$fdisplay(capture_file,"%0d",pixel);
            end else if(pixel!==0)$fatal(1,"invalid or blank pixel leaked");
            if(!active_video)blank_count=blank_count+1;
            if(!hsync)sync_h=sync_h+1;
            if(!vsync)sync_v=sync_v+1;
            total_count=total_count+1;
            if(x==799)begin expected_x=0;
                if(y==524)begin
                    expected_y=0;
                    if(total_count!=420000||blank_count!=112800||sync_h!=50400||sync_v!=1600)$fatal(1,"scan geometry");
                    if(frame_has_image)begin
                        if(active_count!=307200)$fatal(1,"active pixel count");
                        valid_frames=valid_frames+1;
                        if(expected_tag==1)tag1_frames=tag1_frames+1;else tag3_frames=tag3_frames+1;
                    end
                    active_count=0;blank_count=0;sync_h=0;sync_v=0;total_count=0;
                end else expected_y=expected_y+1;
            end else expected_x=expected_x+1;
        end
    end
    task automatic write_frame(input integer tag,count,input bit abort_after);
        integer i;
        begin
            wait(begin_ready);@(negedge clk);begin_tag=tag;begin_valid=1;
            @(negedge clk);begin_valid=0;
            for(i=0;i<count;i=i+1)begin
                if(!pixel_ready)$fatal(1,"write stalled unexpectedly");
                pixel_valid=1;pixel_data=pattern(i%160,i/160,tag);
                @(negedge clk);
            end
            pixel_valid=0;
            if(abort_after)begin abort=1;@(negedge clk);abort=0;end
        end
    endtask
    initial begin
        if($value$plusargs("capture=%s",capture_path))begin capture_file=$fopen(capture_path,"w");if(!capture_file)$fatal(1,"capture open");end
        repeat(4)@(negedge clk);#0.1;reset=0;
        write_frame(1,19200,0);
        wait(image_valid&&display_tag==1);
        write_frame(2,777,1);
        write_frame(3,19200,0);
        wait(tag1_frames>=1&&tag3_frames>=1);
        $display("PASS: %0d complete confirmed 640x480 rasters, %0d exact active scaled pixels; sync geometry and CE exact, 777 aborted pixels never displayed",valid_frames,valid_frames*307200);
        if(capture_file!=0)$fclose(capture_file);
        $finish;
    end
    initial begin #8000000;$fatal(1,"timeout");end
endmodule
