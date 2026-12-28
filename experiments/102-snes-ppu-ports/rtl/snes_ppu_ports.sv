// Original forced-blank/vblank write subset; no physical cycle claim.
module snes_ppu_ports(
    input logic clk,reset,valid,write,
    input logic [23:0] address,
    input logic [7:0] wdata,
    input logic vblank,
    output logic selected,ready,rejected,vram_valid,
    output logic [14:0] vram_word,
    output logic [1:0] vram_lanes,
    output logic [15:0] vram_wdata,
    input logic vram_ready,
    output logic cgram_valid,
    output logic [7:0] cgram_address,
    output logic [14:0] cgram_wdata,
    input logic cgram_ready,
    output logic forced_blank,
    output logic [3:0] brightness,
    input logic restore_valid,
    input logic [47:0] restore_state,
    output logic restore_accepted,
    output logic [47:0] checkpoint
);
    logic inc_high;
    logic [1:0] remap,inc_size;
    logic [15:0] vmaddr;
    logic [7:0] cgaddr,cglow;
    logic cghigh;
    wire safe_access=forced_blank||vblank;
    wire [15:0] regaddr=address[15:0];
    wire [15:0] increment=inc_size==0?16'd1:inc_size==1?16'd32:16'd128;
    wire [15:0] mapped=remap==0?vmaddr:
        remap==1?{vmaddr[15:8],vmaddr[4:0],vmaddr[7:5]}:
        remap==2?{vmaddr[15:9],vmaddr[5:0],vmaddr[8:6]}:
                 {vmaddr[15:10],vmaddr[6:0],vmaddr[9:7]};
    assign checkpoint={5'b0,forced_blank,brightness,inc_high,remap,inc_size,vmaddr,cgaddr,cghigh,cglow};
    assign restore_accepted=restore_valid&&!valid&&!reset&&restore_state[47:43]==0;
    always_comb begin
        selected=0;ready=0;rejected=0;vram_valid=0;cgram_valid=0;
        vram_word=mapped[14:0];vram_lanes=regaddr[0]?2'b10:2'b01;
        vram_wdata={wdata,wdata};cgram_address=cgaddr;cgram_wdata={wdata[6:0],cglow};
        if(!address[22]) case(regaddr)
            16'h2100,16'h2115,16'h2116,16'h2117,16'h2118,16'h2119,
            16'h2121,16'h2122,16'h2139,16'h213a,16'h213b:selected=1;
            default:;
        endcase
        if(valid&&selected&&!reset) begin
            if(!write) rejected=1;
            else case(regaddr)
                16'h2100,16'h2115,16'h2116,16'h2117,16'h2121:ready=1;
                16'h2118,16'h2119:if(safe_access) begin vram_valid=1;ready=vram_ready;end else rejected=1;
                16'h2122:if(safe_access) begin
                    if(cghigh)begin cgram_valid=1;ready=cgram_ready;end else ready=1;
                end else rejected=1;
                default:rejected=1;
            endcase
        end
    end
    always_ff @(posedge clk) begin
        if(reset) begin
            forced_blank<=1;brightness<=0;inc_high<=0;remap<=0;inc_size<=0;
            vmaddr<=0;cgaddr<=0;cghigh<=0;cglow<=0;
        end else if(restore_accepted)
            {forced_blank,brightness,inc_high,remap,inc_size,vmaddr,cgaddr,cghigh,cglow}<=restore_state[42:0];
        else if(valid&&selected&&ready) case(regaddr)
            16'h2100:begin forced_blank<=wdata[7];brightness<=wdata[3:0];end
            16'h2115:begin inc_high<=wdata[7];remap<=wdata[3:2];inc_size<=wdata[1:0];end
            16'h2116:vmaddr[7:0]<=wdata;
            16'h2117:vmaddr[15:8]<=wdata;
            16'h2118:if(!inc_high)vmaddr<=vmaddr+increment;
            16'h2119:if(inc_high)vmaddr<=vmaddr+increment;
            16'h2121:begin cgaddr<=wdata;cghigh<=0;end
            16'h2122:begin cghigh<=!cghigh;if(cghigh)cgaddr<=cgaddr+8'd1;else cglow<=wdata;end
            default:;
        endcase
    end
endmodule

// A single 2bpp tile sampler, not a PPU compositor or timing model.
module snes_tile2_pixel(
    input logic [14:0] tile_base,
    input logic [9:0] tile_number,
    input logic [4:0] palette_base,
    input logic [2:0] x,y,
    input logic hflip,vflip,forced_blank,
    output logic [14:0] tile_word,
    input logic [15:0] planes,
    output logic [7:0] color_address,
    input logic [14:0] palette_word,
    output logic [14:0] rgb555
);
    wire [2:0] px=hflip?3'd7-x:x,py=vflip?3'd7-y:y;
    wire [2:0] bit_index=3'd7-px;
    wire [1:0] color={planes[{1'b1,bit_index}],planes[{1'b0,bit_index}]};
    assign tile_word=tile_base+{2'b0,tile_number,3'b0}+{12'b0,py};
    assign color_address=color==0?8'd0:{1'b0,palette_base,color};
    assign rgb555=forced_blank?15'b0:palette_word;
endmodule
