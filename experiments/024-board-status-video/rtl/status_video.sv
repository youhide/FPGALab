// Original 5x7 bitmap diagnostic text, rendered by the RTL at each pixel.
// 640x480 active, totals 800x525, negative HS/VS. At a nominal 50 MHz input,
// the divide-by-two enable yields nominal 25 MHz pixels. Physical timing and
// the board framework/scaler remain an integration task.
module status_video(
    input logic clk,reset,finished,passed,failed,
    input logic[15:0] checked_count,restore_count,rejection_count,
    input logic[7:0] failure_index,
    input logic[2:0] failure_code,
    input logic[127:0] observed,expected,
    output logic ce_pixel,
    output wire active_video,hsync,vsync,
    output logic[23:0] rgb,
    output logic[9:0] x,y
);
    localparam[23:0] BG=24'h0b1423,CARD=24'h152739,LINE=24'h29445a,
        TEXT=24'he7f2f8,MUTED=24'h8aa8bd,ACCENT=24'h75e4ed,GREEN=24'h39d98a,
        RED=24'hff6b76,AMBER=24'hf3bc78,GOODBG=24'h123e30,BADBG=24'h4b202c;
    logic[255:0] text_line;
    logic[5:0] nchars;
    logic[9:0] origin_x,origin_y,dx,dy;
    logic[1:0] shift;
    logic[7:0] ch;
    logic[2:0] subx;
    logic[9:0] suby;
    logic[23:0] ink,color;
    logic[7:0] chr;
    logic[34:0] bitmap;
    assign active_video=x<640&&y<480;
    assign hsync=!(x>=656&&x<752);
    assign vsync=!(y>=490&&y<492);
    always @(posedge clk)begin
        if(reset)begin x<=0;y<=0;ce_pixel<=0;end
        else begin
            ce_pixel<=~ce_pixel;
            if(ce_pixel)begin
                if(x==799)begin x<=0;if(y==524)y<=0;else y<=y+1'b1;end
                else x<=x+1'b1;
            end
        end
    end
    function automatic [34:0] glyph(input[7:0] c);
        case(c)
            8'h30:glyph=35'b01110100011001110101110011000101110;
            8'h31:glyph=35'b00100011000010000100001000010001110;
            8'h32:glyph=35'b01110100010000100010001000100011111;
            8'h33:glyph=35'b11110000010000101110000010000111110;
            8'h34:glyph=35'b00010001100101010010111110001000010;
            8'h35:glyph=35'b11111100001111000001000011000101110;
            8'h36:glyph=35'b00110010001000011110100011000101110;
            8'h37:glyph=35'b11111000010001000100010000100001000;
            8'h38:glyph=35'b01110100011000101110100011000101110;
            8'h39:glyph=35'b01110100011000101111000010001001100;
            8'h41:glyph=35'b01110100011000111111100011000110001;
            8'h42:glyph=35'b11110100011000111110100011000111110;
            8'h43:glyph=35'b01111100001000010000100001000001111;
            8'h44:glyph=35'b11110100011000110001100011000111110;
            8'h45:glyph=35'b11111100001000011110100001000011111;
            8'h46:glyph=35'b11111100001000011110100001000010000;
            8'h47:glyph=35'b01111100001000010111100011000101111;
            8'h48:glyph=35'b10001100011000111111100011000110001;
            8'h49:glyph=35'b01110001000010000100001000010001110;
            8'h4a:glyph=35'b00111000100001000010000101001001100;
            8'h4b:glyph=35'b10001100101010011000101001001010001;
            8'h4c:glyph=35'b10000100001000010000100001000011111;
            8'h4d:glyph=35'b10001110111010110101100011000110001;
            8'h4e:glyph=35'b10001110011010110011100011000110001;
            8'h4f:glyph=35'b01110100011000110001100011000101110;
            8'h50:glyph=35'b11110100011000111110100001000010000;
            8'h51:glyph=35'b01110100011000110001101011001001101;
            8'h52:glyph=35'b11110100011000111110101001001010001;
            8'h53:glyph=35'b01111100001000001110000010000111110;
            8'h54:glyph=35'b11111001000010000100001000010000100;
            8'h55:glyph=35'b10001100011000110001100011000101110;
            8'h56:glyph=35'b10001100011000110001100010101000100;
            8'h57:glyph=35'b10001100011000110101101011101110001;
            8'h58:glyph=35'b10001100010101000100010101000110001;
            8'h59:glyph=35'b10001100010101000100001000010000100;
            8'h5a:glyph=35'b11111000010001000100010001000011111;
            8'h2d:glyph=35'b00000000000000011111000000000000000;
            8'h2f:glyph=35'b00001000010001000100010001000010000;
            8'h3a:glyph=35'b00000001000010000000001000010000000;
            default:glyph=0;
        endcase
    endfunction
    function automatic [7:0] hexchar(input[3:0] v);
        hexchar=v<10?8'h30+8'(v):8'h41+8'(v)-8'd10;
    endfunction
    function automatic [255:0] hex128(input[127:0] v);
        integer k;
        begin for(k=0;k<32;k=k+1)hex128[255-8*k-:8]=hexchar(v[127-4*k-:4]);end
    endfunction
    // Three decimal digits for the bounded (<=256 command) self-test.
    function automatic [23:0] decimal3(input[8:0] v);
        reg[11:0] bcd;
        integer k;
        begin
            bcd=0;
            for(k=8;k>=0;k=k-1)begin
                if(bcd[3:0]>=5)bcd[3:0]=bcd[3:0]+3;
                if(bcd[7:4]>=5)bcd[7:4]=bcd[7:4]+3;
                if(bcd[11:8]>=5)bcd[11:8]=bcd[11:8]+3;
                bcd={bcd[10:0],v[k]};
            end
            decimal3={8'h30+8'(bcd[11:8]),8'h30+8'(bcd[7:4]),8'h30+8'(bcd[3:0])};
        end
    endfunction
    function automatic bit inside_rect(input integer left,top,right,bottom);
        inside_rect=x>=left&&x<right&&y>=top&&y<bottom;
    endfunction
    always @* begin
        color=BG;ink=TEXT;text_line=0;nchars=0;origin_x=0;origin_y=0;shift=1;
        if(inside_rect(24,22,616,94))color=CARD;
        if(inside_rect(24,22,29,94))color=ACCENT;
        if(inside_rect(436,32,606,84))color=failed?BADBG:(passed?GOODBG:LINE);
        if(inside_rect(436,32,441,84))color=failed?RED:(passed?GREEN:AMBER);
        if(inside_rect(24,110,212,196)||inside_rect(226,110,414,196)||inside_rect(428,110,616,196))color=CARD;
        if(inside_rect(24,110,212,113)||inside_rect(226,110,414,113)||inside_rect(428,110,616,113))color=ACCENT;
        if(inside_rect(24,212,616,338)||inside_rect(24,354,616,438))color=CARD;
        if(inside_rect(38,253,602,254)||inside_rect(38,310,602,311))color=LINE;
        if(inside_rect(24,454,616,455))color=LINE;
        if(inside_rect(38,30,250,58))begin text_line="FPGALAB";nchars=7;origin_x=38;origin_y=30;shift=2;ink=TEXT;end
        else if(inside_rect(38,66,380,80))begin text_line="AUTONOMOUS RALLY TEST";nchars=21;origin_x=38;origin_y=66;ink=MUTED;end
        else if(inside_rect(455,44,605,72))begin
            if(failed)begin text_line="FAIL";nchars=4;ink=RED;shift=2;origin_x=465;end
            else if(passed)begin text_line="PASS";nchars=4;ink=GREEN;shift=2;origin_x=465;end
            else begin text_line="RUNNING";nchars=7;ink=AMBER;origin_x=455;end
            origin_y=44;
        end
        else if(inside_rect(38,122,212,136))begin text_line="COMMANDS";nchars=8;origin_x=38;origin_y=122;ink=MUTED;end
        else if(inside_rect(240,122,414,136))begin text_line="RESTORES";nchars=8;origin_x=240;origin_y=122;ink=MUTED;end
        else if(inside_rect(442,122,616,136))begin text_line="REJECTIONS";nchars=10;origin_x=442;origin_y=122;ink=MUTED;end
        else if(inside_rect(38,150,212,178))begin text_line=256'(decimal3(checked_count[8:0]));nchars=3;origin_x=38;origin_y=150;shift=2;ink=ACCENT;end
        else if(inside_rect(240,150,414,178))begin text_line=256'(decimal3(restore_count[8:0]));nchars=3;origin_x=240;origin_y=150;shift=2;ink=ACCENT;end
        else if(inside_rect(442,150,616,178))begin text_line=256'(decimal3(rejection_count[8:0]));nchars=3;origin_x=442;origin_y=150;shift=2;ink=ACCENT;end
        else if(inside_rect(38,222,602,236))begin text_line="EXPECTED STATE / HEX";nchars=20;origin_x=38;origin_y=222;ink=MUTED;end
        else if(inside_rect(38,264,602,278))begin text_line=hex128(expected);nchars=32;origin_x=38;origin_y=264;ink=TEXT;end
        else if(inside_rect(38,288,602,302))begin text_line="OBSERVED STATE / HEX";nchars=20;origin_x=38;origin_y=288;ink=MUTED;end
        else if(inside_rect(38,319,602,333))begin text_line=hex128(observed);nchars=32;origin_x=38;origin_y=319;ink=failed?RED:GREEN;end
        else if(inside_rect(38,366,602,380))begin text_line="RESULT / REASON";nchars=15;origin_x=38;origin_y=366;ink=MUTED;end
        else if(inside_rect(38,395,602,409))begin
            if(failed)begin text_line={"ERROR ",hexchar({1'b0,failure_code})," / VECTOR ",hexchar(failure_index[7:4]),hexchar(failure_index[3:0])};nchars=19;ink=RED;end
            else if(finished)begin text_line="ALL CHECKS MATCH";nchars=16;ink=GREEN;end
            else begin text_line="EXECUTING TRACE";nchars=15;ink=AMBER;end
            origin_x=38;origin_y=395;
        end
        else if(inside_rect(38,463,602,477))begin text_line="ROLLBACK SELF TEST / NO HOST";nchars=28;origin_x=38;origin_y=463;ink=MUTED;end
        dx=(x-origin_x)>>shift;
        dy=(y-origin_y)>>shift;
        ch=8'(dx/10'd6);subx=3'(dx%10'd6);suby=dy;
        chr=0;bitmap=0;
        if(nchars>0&&ch<nchars&&subx<5&&suby<7)begin
            chr=text_line[(nchars-1-ch)*8+:8];bitmap=glyph(chr);
            if(bitmap[34-(suby*5+subx)])color=ink;
        end
        rgb=active_video?color:24'd0;
    end
endmodule
