`timescale 1ns/1ps
module console_selftest_tb;
    reg clk=0,reset=1;
    wire passed,failed,bad_pass,bad_fail;
    wire [5:0] command_index,bad_index;
    wire [15:0] sample_count,pixel_count;
    wire [31:0] audio_digest,raster_digest;
    wire [3:0] failure_code,bad_code;
    console_selftest dut(clk,reset,passed,failed,command_index,sample_count,pixel_count,audio_digest,raster_digest,failure_code);
    console_selftest #(.INJECT_FAULT(1)) bad(clk,reset,bad_pass,bad_fail,bad_index,,,,,bad_code);
    reg [3:0] select=0;
    wire [7:0] led;
    wire timeout_pass,timeout_fail;
    wire [3:0] timeout_code;
    console_probe probe(clk,!reset,select,led);
    console_selftest #(.TIMEOUT(32)) timeout_dut(clk,reset,timeout_pass,timeout_fail,,,,,,timeout_code);
    always #5 clk=~clk;
    integer i,j,k,rc,mask,f,reference,output_file,q;
    reg [7:0] expected_led;
    integer pixels=0,samples=0,words=0,events=0,expected_amplitude,command_cycles=0;
    integer expected_frames[0:15],expected_kinds[0:15];
    reg[255:0] states[0:7];
    reg[31:0] memory[0:8191];
    reg[4095:0] ref_path,capture_path;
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
    reg seen_four=0,seen_eight=0;
    always @(posedge clk) if(!reset&&!passed&&!failed)begin
        if(dut.phase==4 && command_cycles==0) command_cycles=dut.elapsed;
        if(dut.phase==3&&dut.check_word==0)begin
            f=dut.command_index==8?4:8;
            if(dut.published_regs!==states[f-1])$fatal(1,"state mismatch at barrier");
            for(j=0;j<4096;j=j+1)begin
                if(dut.dut.mem.ram[j]!==memory[(f/4-1)*4096+j])$fatal(1,"RAM mismatch frame %0d word %0d",f,j);
                words=words+1;
            end
            if(f==4)seen_four=1;else seen_eight=1;
        end
        if(dut.sample_valid)begin
            k=samples%128; expected_amplitude=4096-32*k;
            if((k/(expected_kinds[samples/128]?8:4))%2)expected_amplitude=-expected_amplitude;
            if(samples>=events*128||dut.sample_frame!==32'(expected_frames[samples/128])||
              dut.sample_kind!==1'(expected_kinds[samples/128])||dut.sample_index!==7'(k)||
              $signed(dut.sample)!=expected_amplitude)$fatal(1,"PCM mismatch %0d",samples);
            samples=samples+1;
        end
        if(dut.active_video&&dut.image_valid&&dut.phase==5&&pixels<19200&&
          (pixels>0||(dut.pixel_x==0&&dut.pixel_y==0)))begin
            if(dut.display_tag!=8||dut.pixel_x!=pixels%160||dut.pixel_y!=pixels/160||
               dut.display_pixel!==expected_pixel(states[7],dut.pixel_x,dut.pixel_y))$fatal(1,"pixel mismatch %0d",pixels);
            if(i==0)$fdisplay(output_file,"%0d",dut.display_pixel);
            pixels=pixels+1;
        end
    end
    initial begin
        if(!$value$plusargs("reference=%s",ref_path)||!$value$plusargs("capture=%s",capture_path))$fatal(1,"missing paths");
        reference=$fopen(ref_path,"r");output_file=$fopen(capture_path,"w");
        if(!reference||!output_file)$fatal(1,"file open");
        for(j=0;j<8;j=j+1)begin
            rc=$fscanf(reference,"%h %d\n",states[j],mask);
            if(rc!=2)$fatal(1,"oracle state");
            for(k=0;k<2;k=k+1)if((mask>>k)&1)begin
                expected_frames[events]=j;expected_kinds[events]=k;events=events+1;
            end
        end
        for(j=0;j<8192;j=j+1)begin rc=$fscanf(reference,"%h\n",memory[j]);if(rc!=1)$fatal(1,"oracle memory");end
        $fclose(reference);
        for(i=0;i<2;i=i+1) begin
            repeat(4)@(negedge clk);reset=0;
            wait(passed||failed);
            if(failed||!passed||command_index!=25||sample_count!=1664||pixel_count!=19200||!bad_fail||bad_pass||bad_code!=2||bad_index!=8||
              words!=8192||pixels!=19200||samples!=1664||!seen_four||!seen_eight)
                $fatal(1,"verdict code=%d commands=%d samples=%d pixels=%d audio=%h raster=%h bad=%d/%d",failure_code,command_index,sample_count,pixel_count,audio_digest,raster_digest,bad_code,bad_index);
            repeat(10)@(negedge clk);
            if(!timeout_fail||timeout_pass||timeout_code!=6) $fatal(1,"watchdog failure not sticky");
            for(q=0;q<16;q=q+1)begin
                select=q[3:0];#1;
                case(q)
                    0:expected_led=8'h80;
                    1:expected_led=8'd25;
                    2:expected_led=sample_count[7:0];
                    3:expected_led=sample_count[15:8];
                    4:expected_led=pixel_count[7:0];
                    5:expected_led=pixel_count[15:8];
                    6:expected_led=audio_digest[7:0];
                    7:expected_led=audio_digest[15:8];
                    8:expected_led=audio_digest[23:16];
                    9:expected_led=audio_digest[31:24];
                    10:expected_led=raster_digest[7:0];
                    11:expected_led=raster_digest[15:8];
                    12:expected_led=raster_digest[23:16];
                    13:expected_led=raster_digest[31:24];
                    default:expected_led=0;
                endcase
                if(led!==expected_led)$fatal(1,"probe mux mismatch %0d",q);
            end
            @(negedge clk);
            $display("CYCLES: command sequence %0d, total %0d",command_cycles,dut.elapsed);
            $display("PASS: run %0d, %0d commands, %0d exact samples, %0d exact pixels, %0d exact RAM words, audio %h raster %h; injected fault rejected at %0d, watchdog and 16 mux selections passed",i+1,command_index,samples,pixels,words,audio_digest,raster_digest,bad_index);
            reset=1; pixels=0;samples=0;words=0;command_cycles=0;seen_four=0;seen_eight=0;
        end
        $fclose(output_file);
        $finish;
    end
    initial begin #7000000;$fatal(1,"test timeout");end
endmodule
