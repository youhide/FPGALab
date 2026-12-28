// Blank-period PPU memory access including retained VRAM read prefetch and
// CGRAM read selector/open-data bit. Outside blank, refuse memory access.
module snes_ppu_readback(
    input logic clk,reset,valid,write,
    input logic [23:0] address,
    input logic [7:0] wdata,
    input logic vblank,
    output logic selected,ready,rejected,
    output logic [7:0] rdata,
    output logic vram_valid,vram_write,
    output logic [14:0] vram_word,
    output logic [1:0] vram_lanes,
    output logic [15:0] vram_wdata,
    input logic vram_ready,
    input logic [15:0] vram_rdata,
    output logic cgram_valid,cgram_write,
    output logic [7:0] cgram_address,
    output logic [14:0] cgram_wdata,
    input logic cgram_ready,
    input logic [14:0] cgram_rdata,
    output logic forced_blank,
    output logic [3:0] brightness,
    input logic restore_valid,
    input logic [79:0] restore_state,
    output logic restore_accepted,
    output logic [79:0] checkpoint
);
    logic inc_high;
    logic [1:0] remap,inc_size;
    logic [15:0] vmaddr,buffer_word;
    logic buffer_valid;
    logic [7:0] cgaddr,cglow,ppu2_bus;
    logic cghigh;
    wire safe_access=forced_blank||vblank;
    wire [15:0] regaddr=address[15:0];
    wire [15:0] increment=inc_size==0?16'd1:inc_size==1?16'd32:16'd128;
    wire addr_write=write&&(regaddr==16'h2116||regaddr==16'h2117);
    wire [15:0] proposed_addr=regaddr==16'h2116 ?{vmaddr[15:8],wdata}:{wdata,vmaddr[7:0]};
    wire [15:0] logical_addr=addr_write?proposed_addr:vmaddr;
    wire [15:0] mapped=remap==0?logical_addr:
        remap==1?{logical_addr[15:8],logical_addr[4:0],logical_addr[7:5]}:
        remap==2?{logical_addr[15:9],logical_addr[5:0],logical_addr[8:6]}:
                 {logical_addr[15:10],logical_addr[6:0],logical_addr[9:7]};
    wire increment_read=regaddr==16'h2139 ?!inc_high:inc_high;
    assign checkpoint={7'b0,buffer_valid,buffer_word,ppu2_bus,5'b0,forced_blank,brightness,inc_high,
                       remap,inc_size,vmaddr,cgaddr,cghigh,cglow};
    assign restore_accepted=restore_valid&&!valid&&!reset&&restore_state[79:73]==0&&restore_state[47:43]==0;
    always_comb begin
        selected=0;ready=0;rejected=0;vram_valid=0;cgram_valid=0;vram_write=0;cgram_write=0;rdata=0;
        vram_word=mapped[14:0];vram_lanes=regaddr[0]?2'b10:2'b01;
        vram_wdata={wdata,wdata};cgram_address=cgaddr;cgram_wdata={wdata[6:0],cglow};
        if(!address[22])case(regaddr)
            16'h2100,16'h2115,16'h2116,16'h2117,16'h2118,16'h2119,
            16'h2121,16'h2122,16'h2139,16'h213a,16'h213b:selected=1;
            default:;
        endcase
        if(valid&&selected&&!reset)begin
            if(write)case(regaddr)
                16'h2100,16'h2115,16'h2121:ready=1;
                16'h2116,16'h2117:if(safe_access)begin vram_valid=1;ready=vram_ready;end else rejected=1;
                16'h2118,16'h2119:if(safe_access)begin vram_valid=1;vram_write=1;ready=vram_ready;end else rejected=1;
                16'h2122:if(safe_access)begin
                    if(cghigh)begin cgram_valid=1;cgram_write=1;ready=cgram_ready;end else ready=1;
                end else rejected=1;
                default:rejected=1;
            endcase
            else case(regaddr)
                16'h2139,16'h213a:if(safe_access&&buffer_valid)begin
                    rdata=regaddr==16'h2139 ?buffer_word[7:0]:buffer_word[15:8];
                    if(increment_read)begin vram_valid=1;ready=vram_ready;end else ready=1;
                end else rejected=1;
                16'h213b:if(safe_access)begin cgram_valid=1;ready=cgram_ready;
                    rdata=cghigh?{ppu2_bus[7],cgram_rdata[14:8]}:cgram_rdata[7:0];end else rejected=1;
                default:rejected=1;
            endcase
        end
    end
    always_ff @(posedge clk)begin
        if(reset)begin
            forced_blank<=1;brightness<=0;inc_high<=0;remap<=0;inc_size<=0;
            vmaddr<=0;cgaddr<=0;cghigh<=0;cglow<=0;buffer_word<=0;buffer_valid<=0;ppu2_bus<=0;
        end else if(restore_accepted)begin
            {buffer_valid,buffer_word,ppu2_bus}<=restore_state[72:48];
            {forced_blank,brightness,inc_high,remap,inc_size,vmaddr,cgaddr,cghigh,cglow}<=restore_state[42:0];
        end else if(valid&&selected&&ready)begin
            if(write)case(regaddr)
                16'h2100:begin forced_blank<=wdata[7];brightness<=wdata[3:0];end
                16'h2115:begin inc_high<=wdata[7];remap<=wdata[3:2];inc_size<=wdata[1:0];end
                16'h2116,16'h2117:begin vmaddr<=proposed_addr;buffer_word<=vram_rdata;buffer_valid<=1;end
                16'h2118:if(!inc_high)vmaddr<=vmaddr+increment;
                16'h2119:if(inc_high)vmaddr<=vmaddr+increment;
                16'h2121:begin cgaddr<=wdata;cghigh<=0;end
                16'h2122:begin cghigh<=!cghigh;if(cghigh)cgaddr<=cgaddr+8'd1;else cglow<=wdata;end
                default:;
            endcase
            else case(regaddr)
                16'h2139,16'h213a:if(increment_read)begin buffer_word<=vram_rdata;vmaddr<=vmaddr+increment;end
                16'h213b:begin ppu2_bus<=rdata;cghigh<=!cghigh;if(cghigh)cgaddr<=cgaddr+8'd1;end
                default:;
            endcase
        end
    end
endmodule
