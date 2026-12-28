// CPU external-address memory speed table (not target availability).
module snes_access_speed(
    input logic [23:0] address,
    input logic fastrom,
    output logic [3:0] clocks
);
    wire [7:0] bank=address[23:16];
    wire [15:0] off=address[15:0];
    always_comb begin
        clocks=8;
        if(!bank[6]) begin
            if(off>=16'h2000&&off<16'h6000)
                clocks=(off>=16'h4000&&off<16'h4200)?4'd12:4'd6;
            else if(bank[7]&&off[15]&&fastrom)clocks=6;
        end else if(bank[7]&&fastrom)clocks=6;
    end
endmodule

// NTSC noninterlaced dot geometry. Each normal line has 340 dots,
// with dots 323 and 327 taking six master clocks. Odd field line
// 240 is short (all dots four clocks). No measured interrupt offset,
// WRAM refresh, interlace, PAL or physical oscillator is claimed.
module snes_ntsc_time #(parameter bit OVERSCAN=0)(
    input logic clk,reset,master_ce,
    output logic [8:0] hcount,vcount,
    output logic [2:0] subdot,
    output logic [31:0] frame_number,
    output logic hblank,vblank,dot_tick,
    input logic restore_valid,
    input logic [52:0] restore_state,
    output logic restore_accepted,
    output logic [52:0] checkpoint
);
    wire short_line=frame_number[0]&&vcount==240;
    wire long_dot=!short_line&&(hcount==323||hcount==327);
    wire [2:0] last_sub=long_dot?3'd5:3'd3;
    wire restored_short=restore_state[21]&&restore_state[11:3]==240;
    wire restored_long=!restored_short&&(restore_state[20:12]==323||restore_state[20:12]==327);
    assign checkpoint={frame_number,hcount,vcount,subdot};
    assign hblank=hcount>=274||hcount==0;
    assign vblank=vcount>=(OVERSCAN?240:225);
    assign dot_tick=master_ce&&subdot==0&&!reset&&!restore_valid;
    assign restore_accepted=restore_valid&&!master_ce&&!reset&&restore_state[20:12]<340&&
        restore_state[11:3]<262&&restore_state[2:0]<=(restored_long?5:3);
    always_ff @(posedge clk)begin
        if(reset)begin frame_number<=0;hcount<=0;vcount<=0;subdot<=0;end
        else if(restore_accepted){frame_number,hcount,vcount,subdot}<=restore_state;
        else if(master_ce)begin
            if(subdot==last_sub)begin
                subdot<=0;
                if(hcount==339)begin hcount<=0;if(vcount==261)begin vcount<=0;frame_number<=frame_number+1'b1;end
                    else vcount<=vcount+1'b1;
                end else hcount<=hcount+1'b1;
            end else subdot<=subdot+1'b1;
        end
    end
endmodule

// Explicit virtual master ticks for external byte transactions. The
// journal/backend may take arbitrary fabric clocks after the timed
// phase; virtual master time is frozen there. This proves determinism
// independent of storage latency, NOT ability to meet real-time deadlines.
// Internal CPU cycles, dummy accesses, refresh and DMA are not modeled.
module snes_bus_pacer(
    input logic clk,reset,advance,
    input logic cpu_valid,cpu_write,
    input logic [23:0] cpu_address,
    input logic [7:0] cpu_wdata,
    output logic cpu_ready,cpu_rejected,
    output logic [7:0] cpu_rdata,
    output logic bus_valid,bus_write,
    output logic [23:0] bus_address,
    output logic [7:0] bus_wdata,
    input logic bus_ready,bus_rejected,
    input logic [7:0] bus_rdata,
    output logic master_tick,backend_wait,idle,fastrom,
    input logic restore_valid,restore_fastrom,
    output logic restore_accepted
);
    localparam IDLE=0,DELAY=1,ACCESS=2,FAULT=3;
    logic [1:0] phase;
    logic [3:0] remaining,speed;
    logic memsel;
    snes_access_speed speed_table(cpu_address,fastrom,speed);
    assign idle=phase==IDLE;
    assign restore_accepted=restore_valid&&idle&&!cpu_valid&&!reset;
    assign master_tick=phase==DELAY&&advance&&!reset;
    assign backend_wait=phase==ACCESS&&!memsel&&!bus_ready&&!bus_rejected;
    assign bus_valid=phase==ACCESS&&!memsel&&!reset;
    assign cpu_ready=phase==ACCESS&&!reset&&(memsel?bus_write:bus_ready&&!bus_rejected);
    assign cpu_rejected=phase==FAULT||(phase==ACCESS&&(memsel?!bus_write:bus_rejected));
    assign cpu_rdata=memsel?8'b0:bus_rdata;
    always_ff @(posedge clk)begin
        if(reset)begin phase<=IDLE;remaining<=0;bus_address<=0;bus_write<=0;bus_wdata<=0;memsel<=0;fastrom<=0;end
        else case(phase)
            IDLE:if(restore_accepted)fastrom<=restore_fastrom;
                else if(cpu_valid)begin
                    bus_address<=cpu_address;bus_write<=cpu_write;bus_wdata<=cpu_wdata;
                    memsel<=!cpu_address[22]&&cpu_address[15:0]==16'h420d;
                    remaining<=speed;phase<=DELAY;
                end
            DELAY:if(advance)begin remaining<=remaining-1'b1;if(remaining==1)phase<=ACCESS;end
            ACCESS:if(cpu_rejected)phase<=FAULT;
                else if(cpu_ready)begin if(memsel)fastrom<=bus_wdata[0];phase<=IDLE;end
            default:phase<=FAULT;
        endcase
    end
endmodule
