// Canonical 32-bit word location and lane mapping of separate device memories.
// All aliases of WRAM have already resolved to a physical byte address.
module snes_obj_memory_map(
    input logic ram_valid,ram_write,
    input logic [16:0] ram_address,
    input logic [7:0] ram_wdata,
    input logic vram_valid,vram_write,
    input logic [14:0] vram_word,
    input logic [1:0] vram_lanes,
    input logic [15:0] vram_wdata,
    input logic cgram_valid,cgram_write,
    input logic [7:0] cgram_address,
    input logic [14:0] cgram_wdata,
    input logic oam_valid,oam_write,
    input logic [9:0] oam_address,
    input logic [1:0] oam_lanes,
    input logic [15:0] oam_wdata,
    output logic valid,write,conflict,
    output logic [15:0] word_address,
    output logic [3:0] mask,
    output logic [31:0] data,
    input logic ready,
    input logic [31:0] rdata,
    output logic ram_ready,vram_ready,cgram_ready,
    output logic [7:0] ram_rdata,
    output logic [15:0] vram_rdata,
    output logic [14:0] cgram_rdata,
    output logic oam_ready,
    output logic [7:0] oam_rdata
);
    assign conflict=(ram_valid&&vram_valid)||(ram_valid&&cgram_valid)||(vram_valid&&cgram_valid)||(oam_valid&&(ram_valid||vram_valid||cgram_valid));
    assign valid=(ram_valid||vram_valid||cgram_valid||oam_valid)&&!conflict;
    assign oam_ready=oam_valid&&ready&&!conflict;
    assign oam_rdata=rdata[oam_address[1:0]*8+:8];
    assign ram_ready=ram_valid&&ready&&!conflict;
    assign vram_ready=vram_valid&&ready&&!conflict;
    assign cgram_ready=cgram_valid&&ready&&!conflict;
    assign ram_rdata=rdata[ram_address[1:0]*8+:8];
    assign vram_rdata=vram_word[0]?rdata[31:16]:rdata[15:0];
    assign cgram_rdata=cgram_address[0]?rdata[30:16]:rdata[14:0];
    always_comb begin
        word_address=0;mask=0;data=0;write=0;
        if(ram_valid) begin
            word_address={1'b0,ram_address[16:2]};mask=4'b1<<ram_address[1:0];
            data={4{ram_wdata}};write=ram_write;
        end else if(vram_valid) begin
            word_address=16'h8000+{2'b0,vram_word[14:1]};
            mask={2'b0,vram_lanes}<<(vram_word[0]?2:0);
            data={2{vram_wdata}};write=vram_write;
        end else if(oam_valid) begin
            word_address=16'hc080+{8'b0,oam_address[9:2]};
            mask={2'b0,oam_lanes}<<(oam_address[1]?2:0);
            data={2{oam_wdata}};write=oam_write;
        end else if(cgram_valid) begin
            word_address=16'hc000+{9'b0,cgram_address[7:1]};
            mask=cgram_address[0]?4'b1100:4'b0011;
            data={2{1'b0,cgram_wdata}};write=cgram_write;
        end
    end
endmodule

