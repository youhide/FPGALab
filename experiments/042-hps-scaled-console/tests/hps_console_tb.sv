`timescale 1ns/1ps
module hps_console_tb;
    reg clock=0,reset_n=0;
    reg [3:0] select=0;
    wire [7:0] led;
    hps_console_probe dut(clock,reset_n,select,led);
    always #10 clock=~clock;
    integer segments=0,operations=0,pixels=0,samples=0,mux_checks=0;
    integer rc,h,mask,k,expected_sample;
    reg[255:0] expected_state,actual_state;
    reg[4095:0] path;
    reg[31:0] result;
    reg[7:0] expected_led;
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
    always @(posedge clock)if(reset_n&&dut.sample_valid)begin
        k=samples%128;
        expected_sample=4096-32*k;
        if((k/(dut.sample_kind?8:4))%2)expected_sample=-expected_sample;
        if(dut.sample_frame!=0||dut.sample_index!=k||!mask[dut.sample_kind]||$signed(dut.sample)!=expected_sample)
            $fatal(1,"PCM mismatch");
        if(mask==3 && dut.sample_kind!= (samples/128!=0))$fatal(1,"PCM event order");
        samples=samples+1;
    end
    always @(posedge clock)if(reset_n&&dut.ce_pixel)begin
        if(dut.active_video!==(dut.pixel_x<640&&dut.pixel_y<480)||
           dut.hsync!==(!(dut.pixel_x>=656&&dut.pixel_x<752))||
           dut.vsync!==(!(dut.pixel_y>=490&&dut.pixel_y<492)))$fatal(1,"sync geometry mismatch");
    end
    always @(posedge clock)if(reset_n&&dut.ce_pixel&&dut.active_video&&dut.image_valid&&pixels<307200)begin
        if(!capture && dut.pixel_x==0&&dut.pixel_y==0)capture=1;
        if(capture)begin
            if(dut.display_tag!=1||dut.pixel_x!=pixels%640||dut.pixel_y!=pixels/640||
                dut.display_pixel!==expected_pixel(expected_state,dut.pixel_x/4,dut.pixel_y/4))$fatal(1,"pixel mismatch %0d",pixels);
            if(capture_file!=0)$fdisplay(capture_file,"%0d",dut.display_pixel);
            pixels=pixels+1;
        end
    end
    task automatic segment(input[2:0] kind,input[27:0] body,output[15:0] data);
        reg phase;
        integer ticks;
        begin
            #7;dut.hps.gp_out[30:0]={kind,body};
            #23;phase=!dut.hps.gp_out[31];dut.hps.gp_out[31]=phase;ticks=0;
            while(dut.gp_in[31]!==phase)begin @(negedge clock);ticks=ticks+1;if(ticks>100)$fatal(1,"GP timeout");end
            if(dut.gp_in[30:16]!==0)$fatal(1,"GP error");
            data=dut.gp_in[15:0];segments=segments+1;
            repeat(2)@(negedge clock);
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
        repeat(4)@(negedge clock);reset_n=1;repeat(4500)@(negedge clock);
        mmio_read(0,result);if(!result[1])$fatal(1,"boot not ready");
        execute(1,1,0,0);
        for(i=0;i<8;i=i+1)begin mmio_read(6'(8+i),result);actual_state[i*32+:32]=result;end
        if(actual_state!==expected_state)$fatal(1,"register snapshot wrong");
        execute(3,0,0,1);execute(4,0,0,2);
        for(j=0;j<128;j=j+1)begin
            repeat(67)@(negedge clock);
            for(i=0;i<16;i=i+1)begin
                select=i[3:0];#0.2;
                case(i)
                    0:expected_led=dut.display_pixel;
                    1:expected_led={1'b0,dut.ce_pixel,dut.hsync,dut.vsync,dut.sample_valid,dut.sample_kind,dut.active_video,dut.image_valid};
                    2:expected_led=dut.sample[7:0];
                    3:expected_led=dut.sample[15:8];
                    4:expected_led=dut.pixel_x[7:0];
                    5:expected_led=dut.pixel_y[7:0];
                    6:expected_led={1'b0,dut.sample_index};
                    7,8,9,10:expected_led=dut.display_tag[(i-7)*8+:8];
                    11,12,13,14:expected_led=dut.sample_frame[(i-11)*8+:8];
                    default:expected_led={dut.gp_in[31],dut.gp_in[30:28],dut.bus_valid,dut.bus_ready,dut.bus_rsp_valid,dut.bus_rsp_error};
                endcase
                if(led!==expected_led)$fatal(1,"mux discrepancy");
                mux_checks=mux_checks+1;
            end
        end
        wait(pixels==307200);
        if(samples!=128*((mask&1)+((mask>>1)&1)) || segments!=operations*2)$fatal(1,"output counts");
        $display("PASS: HPS behavioral wrapper, %0d GP segments, %0d bus operations, 8 exact register words, %0d pixels, %0d PCM samples, %0d mux checks",segments,operations,pixels,samples,mux_checks);
        if(capture_file!=0)$fclose(capture_file);
        $finish;
    end
    initial begin #100000000;$fatal(1,"timeout");end
endmodule
