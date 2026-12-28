// Conservative CPU-visible cartridge/WRAM aperture, not a complete SNES bus.
// Unimplemented regions are distinguished from open bus instead of silently
// treating missing hardware as functional.
module snes_aperture(
    input logic [23:0] address,
    output logic [2:0] target,
    output logic [21:0] offset
);
    localparam WRAM=3'd1, ROM=3'd2, WMPORT=3'd3, UNSUPPORTED=3'd0;
    wire [7:0] bank=address[23:16];
    wire [15:0] a=address[15:0];
    wire system_bank=!bank[6];
    always_comb begin
        target=UNSUPPORTED;
        offset=0;
        if(bank==8'h7e || bank==8'h7f) begin
            target=WRAM; offset={5'b0,bank[0],a};
        end else if(system_bank && a<16'h2000) begin
            target=WRAM; offset={9'b0,a[12:0]};
        end else if(system_bank && a>=16'h2180 && a<=16'h2183) begin
            target=WMPORT; offset={20'b0,a[1:0]};
        end else if(a[15]) begin
            target=ROM; offset={bank[6:0],a[14:0]};
        end
    end
endmodule

// A successful request accepts exactly one byte. Backpressure never mutates
// the pointer or MDR. A missing target fails closed (no acknowledge).
// The pointer/MDR checkpoint and external RAM must be restored together at
// a quiescent system boundary; this module does not provide a RAM journal.
module snes_bus(
    input logic clk, reset,
    input logic valid, write,
    input logic [23:0] address,
    input logic [7:0] wdata,
    output logic ready, rejected,
    output logic [7:0] rdata,
    output logic ram_valid,ram_write,
    output logic [16:0] ram_address,
    output logic [7:0] ram_wdata,
    input logic ram_ready,
    input logic [7:0] ram_rdata,
    output logic rom_valid,
    output logic [21:0] rom_address,
    input logic rom_ready,
    input logic [7:0] rom_rdata,
    input logic restore_valid,
    input logic [24:0] restore_state,
    output logic restore_accepted,
    output logic [24:0] checkpoint
);
    logic [2:0] target;
    logic [21:0] offset;
    logic [16:0] pointer;
    logic [7:0] mdr;
    snes_aperture decode(address,target,offset);
    assign checkpoint={pointer,mdr};
    assign restore_accepted=restore_valid && !valid && !reset;
    always_comb begin
        ready=0; rejected=0; rdata=mdr;
        ram_valid=0; ram_write=write; ram_address=offset[16:0];
        ram_wdata=wdata; rom_valid=0; rom_address=offset;
        if(valid && !reset) begin
            case(target)
            1: begin ram_valid=1; ready=ram_ready; rdata=ram_rdata; end
            2: if(write) rejected=1;
               else begin rom_valid=1; ready=rom_ready; rdata=rom_rdata; end
            3: if(offset==0) begin
                   ram_valid=1; ram_address=pointer; ready=ram_ready; rdata=ram_rdata;
               end else if(write) ready=1;
               else rejected=1; // write-only port read semantics not implemented
            default: rejected=1;
            endcase
        end
    end
    always_ff @(posedge clk) begin
        if(reset) begin pointer<=0; mdr<=0; end // deterministic lab reset, not measured silicon power-up
        else if(restore_accepted) begin pointer<=restore_state[24:8]; mdr<=restore_state[7:0]; end
        else if(valid && ready) begin
            mdr<=write?wdata:rdata;
            if(target==3) case(offset)
                0: pointer<=pointer+17'd1;
                1: if(write) pointer[7:0]<=wdata;
                2: if(write) pointer[15:8]<=wdata;
                3: if(write) pointer[16]<=wdata[0];
                default: ;
            endcase
        end
    end
endmodule
