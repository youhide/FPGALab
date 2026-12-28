// Compose the conservative Study 100 memory aperture with CPU I/O.
// A single system MDR tracks accepted bytes from either target.
module snes_ppu_system(
    input logic clk,reset,step,
    output logic idle,done,fault,rejected,
    output logic [127:0] cpu_state,
    output logic [144:0] device_state, // global MDR, memory port, CPU I/O, PPU
    input logic restore_valid,
    input logic [127:0] restore_cpu,
    input logic [144:0] restore_devices,
    output logic restore_accepted,
    input logic vblank,hblank,dot_tick,
    input logic [8:0] hcount,vcount,
    input logic [11:0] pad1,pad2,
    output logic [1:0] interrupt_accepted,
    output logic ram_valid,ram_write,
    output logic [16:0] ram_address,
    output logic [7:0] ram_wdata,
    input logic ram_ready,
    input logic [7:0] ram_rdata,
    output logic rom_valid,
    output logic [21:0] rom_address,
    input logic rom_ready,
    input logic [7:0] rom_rdata,
    output logic vram_valid,
    output logic [14:0] vram_word,
    output logic [1:0] vram_lanes,
    output logic [15:0] vram_wdata,
    input logic vram_ready,
    output logic cgram_valid,
    output logic [7:0] cgram_address,
    output logic [14:0] cgram_wdata,
    input logic cgram_ready,
    output logic forced_blank,
    output logic [3:0] brightness
);
    logic valid,write,ready,io_select,io_ready,io_reject,mem_ready,mem_reject;
    logic [23:0] address;
    logic [7:0] wdata,rdata,io_rdata,mem_rdata,mdr;
    logic [24:0] mem_state;
    logic [63:0] io_state;
    logic nmi,irq,cpu_restored,mem_restored,io_restored;
    logic ppu_select,ppu_ready,ppu_reject,ppu_restored;
    logic [47:0] ppu_state;
    // Explicit prevalidation avoids split restore if CPU checkpoint is invalid.
    wire [7:0] flags=restore_cpu[119:112];
    wire canonical=restore_cpu[127:123]==0&&!(restore_cpu[122]&&restore_cpu[121])&&
        (!restore_cpu[120]||(flags[5:4]==2'b11&&restore_cpu[63:56]==8'h01))&&
        (!flags[4]||(restore_cpu[31:24]==0&&restore_cpu[47:40]==0));
    wire restore_all=restore_valid&&idle&&!valid&&!reset&&canonical&&restore_devices[111:106]==0&&restore_devices[47:43]==0;
    assign ready=ppu_select?ppu_ready:io_select?io_ready:mem_ready;
    assign rdata=ppu_select?mdr:io_select?io_rdata:mem_rdata;
    assign rejected=ppu_select?ppu_reject:io_select?io_reject:mem_reject;
    assign device_state={mdr,mem_state,io_state,ppu_state};
    always_ff @(posedge clk) begin
        if(reset)begin mdr<=0;restore_accepted<=0;end
        else begin
            restore_accepted<=restore_all;
            if(restore_all) mdr<=restore_devices[144:137];
            else if(valid&&ready) mdr<=write?wdata:rdata;
        end
    end
    cpu816_interrupt cpu(clk,reset,step&&!restore_valid,idle,done,fault,
        valid,write,address,wdata,ready,rdata,restore_all,restore_cpu,cpu_restored,
        cpu_state,irq,nmi,interrupt_accepted);
    snes_bus mem(clk,reset,valid&&!io_select&&!ppu_select,write,address,wdata,mem_ready,mem_reject,mem_rdata,
        ram_valid,ram_write,ram_address,ram_wdata,ram_ready,ram_rdata,
        rom_valid,rom_address,rom_ready,rom_rdata,restore_all,restore_devices[136:112],mem_restored,mem_state);
    snes_cpu_io io(clk,reset,valid,write,address,wdata,mdr,io_select,io_ready,io_reject,io_rdata,
        vblank,hblank,dot_tick,hcount,vcount,pad1,pad2,interrupt_accepted==2'b10,nmi,irq,
        restore_all,restore_devices[111:48],io_restored,io_state);
    snes_ppu_ports ppu(clk,reset,valid,write,address,wdata,vblank,ppu_select,ppu_ready,ppu_reject,
        vram_valid,vram_word,vram_lanes,vram_wdata,vram_ready,cgram_valid,cgram_address,
        cgram_wdata,cgram_ready,forced_blank,brightness,restore_all,restore_devices[47:0],ppu_restored,ppu_state);
endmodule
