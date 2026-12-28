// Frame-latched diagnostic raster. Decode on the non-pixel half-cycle;
// pixel/color are stable before the next CE_PIXEL sampling edge.
// All logic uses the existing framework 50 MHz core clock.
module latest_screen(
    input logic clk,reset,diagnostic_reset,passed,failed,
    input logic [15:0] commands,corrections,rejections,publications,
    input logic [159:0] observed,expected,
    output logic ce_pixel,
    output wire active_video,hsync,vsync,
    output logic [23:0] rgb,
    output logic [9:0] x,y
);
    localparam [23:0] BG=24'h0b1423,CARD=24'h17293b,ACCENT=24'h75e4ed,
        TEXT=24'he7f2f8,MUTED=24'h91a6b9,AMBER=24'hf3bc78,GREEN=24'h39d98a,RED=24'hff6b76,
        GOOD=24'h123e30,BAD=24'h4b202c;
    logic snap_pass,snap_fail;
    logic [15:0] snap_commands,snap_corrections,snap_rejections,snap_publications;
    logic [159:0] snap_observed,snap_expected;
    wire [5:0] col=x[9:4],row=y[9:4];
    wire [2:0] glyph_x=x[3:1],glyph_y=y[3:1];
    logic [7:0] character,char_reg;
    logic [23:0] foreground,background,fg_reg,bg_reg;
    logic [2:0] gx_reg,gy_reg;
    logic [34:0] bitmap;
    assign active_video=x<640&&y<480;
    assign hsync=!(x>=656&&x<752);
    assign vsync=!(y>=490&&y<492);

    function automatic [7:0] hexchar(input logic[3:0] v);
        hexchar=v<10?8'h30+8'(v):8'h41+8'(v)-8'd10;
    endfunction
    function automatic [7:0] label_char(input logic [319:0] text,input logic[5:0] length,index);
        begin
            if(index<length)label_char=text[(length-1-index)*8+:8];
            else label_char=0;
        end
    endfunction
    function automatic [7:0] hex32char(input logic[31:0] v,input logic[5:0] index);
        hex32char=index<8?hexchar(v[(7-index)*4+:4]):8'b0;
    endfunction
    function automatic [7:0] cpu_char(input logic[127:0] v,input logic[5:0] index);
        cpu_char=index<32?hexchar(v[(31-index)*4+:4]):8'b0;
    endfunction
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
    always_comb begin
        character=0;foreground=TEXT;background=BG;
        if(col>=1&&col<=38&&row>=1&&row<=5)background=CARD;
        if(col>=1&&col<=38&&row>=7&&row<=15)background=CARD;
        if(col>=1&&col<=38&&row>=17&&row<=23)background=CARD;
        if(col==1&&(row==1||row==2||row==3||row==4||row==5))background=ACCENT;
        if(row==2&&col>=3)character=label_char("FPGALAB CPU/APU",15,col-3);
        else if(row==3&&col>=3)begin
            character=label_char("AUTONOMOUS ROLLBACK",19,col-3);foreground=MUTED;
        end else if(row==4&&col>=3&&col<=38)begin
            if(snap_fail)begin character=label_char("FAIL",4,col-3);foreground=RED;end
            else if(snap_pass)begin character=label_char("PASS",4,col-3);foreground=GREEN;end
            else begin character=label_char("RUNNING",7,col-3);foreground=AMBER;end
            background=snap_fail?BAD:snap_pass?GOOD:CARD;
        end else if(row==6&&col>=3)begin
            character=label_char("COUNTERS / HEX",14,col-3);foreground=MUTED;
        end else if(row==8&&col>=3)begin
            if(col<20)character=label_char("BOOT SLICES",11,col-3);
            else if(col<24)character=hex32char({16'b0,snap_commands},col-16);
        end else if(row==10&&col>=3)begin
            if(col<20)character=label_char("NONZERO PCM",11,col-3);
            else if(col<24)character=hex32char({16'b0,snap_corrections},col-16);
        end else if(row==12&&col>=3)begin
            if(col<20)character=label_char("PCM SAMPLES",11,col-3);
            else if(col<24)character=hex32char({16'b0,snap_rejections},col-16);
        end else if(row==14&&col>=3)begin
            if(col<20)character=label_char("WORDS LOW16",11,col-3);
            else if(col<24)character=hex32char({16'b0,snap_publications},col-16);
        end else if(row==17&&col>=3)begin
            character=label_char("EXPECTED DATA / HEX",19,col-3);foreground=MUTED;
        end else if(row==18&&col>=3&&col<35)begin
            character=cpu_char(snap_expected[159:32],col-3);foreground=ACCENT;
        end else if(row==19&&col>=3)begin
            if(col<20)character=label_char("EXPECTED COUNTS",15,col-3);
            else if(col<28)character=hex32char(snap_expected[31:0],col-20);
        end else if(row==20&&col>=3)begin
            character=label_char("OBSERVED DATA / HEX",19,col-3);foreground=MUTED;
        end else if(row==21&&col>=3&&col<35)begin
            character=cpu_char(snap_observed[159:32],col-3);foreground=snap_fail?RED:ACCENT;
        end else if(row==22&&col>=3)begin
            if(col<20)character=label_char("OBSERVED COUNTS",15,col-3);
            else if(col<28)character=hex32char(snap_observed[31:0],col-20);
        end else if(row==26&&col>=3)begin
            character=label_char("MENU RESET TO REPEAT",20,col-3);foreground=MUTED;
        end else if(row==27&&col>=3)begin
            character=label_char("DIAGNOSTIC / NOT A GAME CORE",28,col-3);foreground=MUTED;
        end
    end
    always_ff @(posedge clk)begin
        if(reset)begin
            x<=0;y<=0;ce_pixel<=0;char_reg<=0;fg_reg<=0;bg_reg<=0;gx_reg<=0;gy_reg<=0;
            snap_pass<=0;snap_fail<=0;snap_commands<=0;snap_corrections<=0;
            snap_rejections<=0;snap_publications<=0;snap_observed<=0;snap_expected<=0;
        end else begin
            ce_pixel<=~ce_pixel;
            if(!ce_pixel)begin
                char_reg<=character;fg_reg<=foreground;bg_reg<=background;gx_reg<=glyph_x;gy_reg<=glyph_y;
            end else if(x==799)begin
                x<=0;
                if(y==524)y<=0;else y<=y+1'b1;
            end else x<=x+1'b1;
            // A diagnostic reset immediately invalidates the old verdict.
            // Ordinary telemetry otherwise updates once at the raster boundary.
            if(diagnostic_reset)begin
                snap_pass<=0;snap_fail<=0;snap_commands<=0;snap_corrections<=0;
                snap_rejections<=0;snap_publications<=0;snap_observed<=0;snap_expected<=0;
            end else if(ce_pixel&&x==799&&y==524)begin
                snap_pass<=passed;snap_fail<=failed;snap_commands<=commands;
                snap_corrections<=corrections;snap_rejections<=rejections;snap_publications<=publications;
                snap_observed<=observed;snap_expected<=expected;
            end
        end
    end
    always_comb begin
        bitmap=glyph(char_reg);
        rgb=active_video?bg_reg:24'd0;
        if(active_video&&gx_reg<5&&gy_reg<7&&bitmap[34-(gy_reg*5+gx_reg)])rgb=fg_reg;
    end
endmodule
