// Original CPU, virtual external bus timing, PPU/CPU ports and bounded DMA.
// One shared device bus and one atomic quiescent checkpoint.
module snes_console_diagnostic_system(
    input logic clk,reset,step,advance,idle_master_enable,
    output logic idle,done,fault,rejected,
    output logic [127:0] cpu_state,
    output logic [2282:0] device_state,
    input logic restore_valid,
    input logic [127:0] restore_cpu,
    input logic [2282:0] restore_devices,
    output logic restore_accepted,
    input logic [11:0] pad1,pad2,
    input logic frame_open,
    input logic [7:0] free_pages,
    output logic master_tick,backend_wait,
    output logic [31:0] raster_field,
    output logic [8:0] hcount,vcount,
    output logic ram_valid,ram_write,
    output logic [16:0] ram_address,
    output logic [7:0] ram_wdata,
    input logic ram_ready,
    input logic [7:0] ram_rdata,
    output logic rom_valid,
    output logic [21:0] rom_address,
    input logic rom_ready,
    input logic [7:0] rom_rdata,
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
    output logic [23:0] bg_map,output logic [11:0] bg_tile,
    output logic [29:0] scroll_x,scroll_y,
    output logic [7:0] bg_mode,output logic [3:0] main_enable,
    output logic oam_valid,oam_write,
    output logic [9:0] oam_address,
    output logic [1:0] oam_lanes,
    output logic [15:0] oam_wdata,
    input logic oam_ready,
    input logic [7:0] oam_rdata,
    output logic aram_valid,aram_write,output logic [15:0] aram_address,output logic [7:0] aram_wdata,
    input logic aram_ready,input logic [7:0] aram_rdata,
    output logic pcm_valid,output logic signed [15:0] pcm_left,pcm_right
);
    logic cpu_idle,cpu_fault,cpu_valid,cpu_write,cpu_ready,cpu_rejected,cpu_restored;
    logic [23:0] cpu_address;logic [7:0] cpu_wdata,cpu_rdata;
    logic [1:0] irq_ack;
    logic paced_valid,paced_write,paced_ready,paced_rejected,pacer_idle,pacer_tick,pacer_wait,fastrom,pacer_restored;
    logic [23:0] paced_address;logic [7:0] paced_wdata,paced_rdata;
    logic dma_selected,dma_ready,dma_rejected,dma_block,dma_owner,dma_done,dma_fault,dma_tick,dma_valid,dma_write,dma_restored;
    logic [23:0] dma_address;logic [7:0] dma_wdata,dma_rdata;
    logic [455:0] dma_cp;
    logic hdma_selected,hdma_ready,hdma_rejected,hdma_block,hdma_owner,hdma_fault,hdma_tick,hdma_valid,hdma_write,hdma_restored;
    logic [23:0] hdma_address;logic [7:0] hdma_wdata,hdma_rdata,hdma_enabled;
    logic [415:0] hdma_cp;
    logic apu_selected,apu_ready,apu_rejected,apu_fault,apu_restored;logic [7:0] apu_rdata;logic [735:0] apu_cp;logic apu_busy;
    wire apu_hold=apu_busy;
    wire protected_dma=(paced_address[15:0]==16'h420b&&(paced_wdata&hdma_enabled)!=0)||
      (paced_address[15:0]>=16'h4300&&paced_address[15:0]<=16'h4376&&hdma_enabled[paced_address[6:4]]);
    wire dma_veto=protected_dma&&paced_write&&dma_selected;
    logic shared_ready,shared_rejected;
    logic [7:0] shared_rdata;
    wire shared_valid=!apu_hold&&(hdma_owner?hdma_valid:dma_owner?dma_valid:paced_valid&&!dma_selected&&!hdma_selected);
    wire shared_write=hdma_owner?hdma_write:dma_owner?dma_write:paced_write;
    wire [23:0] shared_address=hdma_owner?hdma_address:dma_owner?dma_address:paced_address;
    wire [7:0] shared_wdata=hdma_owner?hdma_wdata:dma_owner?dma_wdata:paced_wdata;
    logic io_selected,io_ready,io_rejected,nmi,irq,io_restored;
    logic [7:0] io_rdata,mdr;
    logic [143:0] io_cp;
    logic ppu_selected,ppu_ready,ppu_rejected,ppu_restored;
    logic [79:0] ppu_cp;
    logic [7:0] ppu_rdata;
    logic bg_selected,bg_ready,bg_rejected,bg_restored;
    logic [159:0] bg_cp;
    logic math_selected,math_ready,math_rejected,math_busy,math_restored;
    logic [7:0] math_rdata;logic [111:0] math_cp;
    logic oam_selected,oam_port_ready,oam_rejected,oam_restored;logic [7:0] oam_port_rdata;logic [39:0] oam_cp;
    logic mem_ready,mem_rejected,mem_restored;
    logic [7:0] mem_rdata;
    logic [24:0] mem_cp;
    logic [2:0] subdot;
    logic hblank,vblank,dot_tick,time_restored;
    logic [52:0] time_cp;
    wire [7:0] flags=restore_cpu[119:112];
    wire canonical_cpu=restore_cpu[127:123]==0&&!(restore_cpu[122]&&restore_cpu[121])&&
        (!restore_cpu[120]||(flags[5:4]==2'b11&&restore_cpu[63:56]==8'h01))&&
        (!flags[4]||(restore_cpu[31:24]==0&&restore_cpu[47:40]==0));
    wire [52:0] time_target=restore_devices[766:714];
    wire restored_short=time_target[21]&&time_target[11:3]==240;
    wire restored_long=!restored_short&&(time_target[20:12]==323||time_target[20:12]==327);
    wire canonical_time=time_target[20:12]<340&&time_target[11:3]<262&&time_target[2:0]<=(restored_long?5:3);
    wire [7:0] canonical_hdma_count;
    for(genvar r=0;r<8;r++)assign canonical_hdma_count[r]=restore_devices[1131+r*49+40+:8]<=128;
    wire canonical_hdma=restore_devices[1546:1539]==0&&(restore_devices[1530:1523]&~restore_devices[1538:1531])==0&&(&canonical_hdma_count);
    wire [4:0] apu_restore_phase=restore_devices[1763:1759];
    wire canonical_apu=restore_devices[2282:2172]==0&&restore_devices[2155:2152]==0&&restore_devices[2026:2003]==0&&restore_devices[1898:1873]==0&&restore_devices[1802:1764]==0&&restore_devices[1571:1547]<21477272&&
      (apu_restore_phase==0||apu_restore_phase==2||apu_restore_phase==3||apu_restore_phase==5||apu_restore_phase==7||apu_restore_phase==9||apu_restore_phase==11||apu_restore_phase==14||apu_restore_phase==16);
    wire restore_all=restore_valid&&idle&&!reset&&canonical_cpu&&canonical_time&&
        restore_devices[930:925]==0&&restore_devices[862:860]<6&&restore_devices[867:863]<=16&&
        (restore_devices[868]||restore_devices[867:863]<=8)&&
        (restore_devices[867:863]!=0||restore_devices[862:860]==0)&&canonical_apu&&canonical_hdma&&restore_devices[1130:1123]==0&&(restore_devices[1122:1115]==0||(!restore_devices[1122]&&restore_devices[1117:1115]==1))&&restore_devices[818:767]==0&&restore_devices[970:960]==0&&restore_devices[712:705]==0&&restore_devices[223:222]==0&&restore_devices[157:145]<=4224&&restore_devices[143:138]==0&&restore_devices[79:73]==0&&restore_devices[47:43]==0;
    assign idle=cpu_idle&&pacer_idle&&!dma_block&&!hdma_block&&!apu_hold;
    assign fault=cpu_fault||dma_fault||hdma_fault||apu_fault;
    assign rejected=cpu_rejected||((dma_owner||hdma_owner)&&shared_rejected);
    wire idle_master_tick=idle_master_enable&&idle&&cpu_state[121]&&!step&&!restore_valid&&!reset;
    assign master_tick=pacer_tick||dma_tick||hdma_tick||idle_master_tick;
    assign backend_wait=apu_hold||pacer_wait||((dma_owner&&dma_valid||hdma_owner&&hdma_valid)&&!shared_ready&&!shared_rejected);
    assign device_state={apu_cp,hdma_cp,bg_cp,oam_cp,math_cp,52'b0,time_cp,fastrom,dma_cp,mdr,mem_cp,io_cp,ppu_cp};
    assign paced_ready=!apu_hold&&!dma_owner&&!hdma_owner&&(hdma_selected?hdma_ready:dma_selected?(dma_ready&&!dma_veto):shared_ready);
    assign paced_rejected=!apu_hold&&!dma_owner&&!hdma_owner&&(hdma_selected?hdma_rejected:dma_selected?(dma_rejected||dma_veto):shared_rejected);
    assign paced_rdata=hdma_selected?hdma_rdata:dma_selected?dma_rdata:shared_rdata;
    assign shared_ready=apu_hold?0:apu_selected?apu_ready:oam_selected?oam_port_ready:math_selected?math_ready:bg_selected?bg_ready:io_selected?io_ready:ppu_selected?ppu_ready:mem_ready;
    assign shared_rejected=apu_hold?0:apu_selected?apu_rejected:oam_selected?oam_rejected:math_selected?math_rejected:bg_selected?bg_rejected:io_selected?io_rejected:ppu_selected?ppu_rejected:mem_rejected;
    assign shared_rdata=apu_selected?apu_rdata:oam_selected?oam_port_rdata:math_selected?math_rdata:bg_selected?mdr:io_selected?io_rdata:ppu_selected?ppu_rdata:mem_rdata;
    always_ff @(posedge clk)begin
        if(reset)begin mdr<=0;restore_accepted<=0;end
        else begin
            restore_accepted<=restore_all;
            if(restore_all)mdr<=restore_devices[256:249];
            else if(cpu_valid&&cpu_ready)mdr<=cpu_write?cpu_wdata:cpu_rdata;
            else if((dma_owner&&dma_valid||hdma_owner&&hdma_valid)&&shared_ready)mdr<=shared_write?shared_wdata:shared_rdata;
        end
    end
    cpu816_interrupt cpu(clk,reset,step&&idle&&!restore_valid,cpu_idle,done,cpu_fault,cpu_valid,cpu_write,cpu_address,cpu_wdata,
        cpu_ready,cpu_rdata,restore_all,restore_cpu,cpu_restored,cpu_state,irq,nmi,irq_ack);
    snes_apu_pacer pacer(clk,reset,advance,apu_hold,cpu_valid&&!(hdma_block&&pacer_idle),cpu_write,cpu_address,cpu_wdata,cpu_ready,cpu_rejected,cpu_rdata,
        paced_valid,paced_write,paced_address,paced_wdata,paced_ready,paced_rejected,paced_rdata,
        pacer_tick,pacer_wait,pacer_idle,fastrom,restore_all,restore_devices[713],pacer_restored);
    snes_apu_dma dma(clk,reset,!apu_hold,paced_valid&&!dma_owner&&!hdma_owner&&!dma_veto&&!apu_hold,paced_write,paced_address,paced_wdata,dma_selected,dma_ready,dma_rejected,dma_rdata,
        frame_open,free_pages,cpu_idle&&pacer_idle,dma_block,dma_owner,dma_done,dma_fault,dma_tick,
        dma_valid,dma_write,dma_address,dma_wdata,shared_ready,shared_rejected,shared_rdata,restore_all,restore_devices[712:257],dma_restored,dma_cp);
    snes_ntsc_time timebase(clk,reset,master_tick,hcount,vcount,subdot,raster_field,hblank,vblank,dot_tick,
        restore_all,time_target,time_restored,time_cp);
    snes_autojoy_io io(clk,reset,master_tick,shared_valid,shared_write,shared_address,shared_wdata,mdr,io_selected,io_ready,io_rejected,io_rdata,
        vblank,hblank,dot_tick,hcount,vcount,pad1,pad2,irq_ack==2'b10,nmi,irq,restore_all,restore_devices[223:80],io_restored,io_cp);
    snes_ppu_readback ppu(clk,reset,shared_valid,shared_write,shared_address,shared_wdata,vblank,ppu_selected,ppu_ready,ppu_rejected,ppu_rdata,
        vram_valid,vram_write,vram_word,vram_lanes,vram_wdata,vram_ready,vram_rdata,
        cgram_valid,cgram_write,cgram_address,cgram_wdata,cgram_ready,cgram_rdata,
        forced_blank,brightness,restore_all,restore_devices[79:0],ppu_restored,ppu_cp);
    snes_bus mem(clk,reset,shared_valid&&!io_selected&&!ppu_selected&&!bg_selected&&!math_selected&&!oam_selected&&!apu_selected,shared_write,shared_address,shared_wdata,
        mem_ready,mem_rejected,mem_rdata,ram_valid,ram_write,ram_address,ram_wdata,ram_ready,ram_rdata,
        rom_valid,rom_address,rom_ready,rom_rdata,restore_all,restore_devices[248:224],mem_restored,mem_cp);
    snes_mode1_regs bg(clk,reset,shared_valid,shared_write,shared_address,shared_wdata,bg_selected,bg_ready,bg_rejected,
        bg_map,bg_tile,scroll_x,scroll_y,bg_mode,main_enable,restore_all,restore_devices[1130:971],bg_restored,bg_cp);
    snes_cpu_math math(clk,reset,master_tick,shared_valid,shared_write,shared_address,shared_wdata,
        math_selected,math_ready,math_rejected,math_rdata,math_busy,restore_all,restore_devices[930:819],math_restored,math_cp);
    snes_oam_ports oam(clk,reset,shared_valid,shared_write,shared_address,shared_wdata,
        forced_blank,vblank,oam_selected,oam_port_ready,oam_rejected,oam_port_rdata,
        oam_valid,oam_write,oam_address,oam_lanes,oam_wdata,oam_ready,oam_rdata,
        restore_all,restore_devices[970:931],oam_restored,oam_cp);
    snes_console_hdma hdma(clk,reset,!apu_hold,paced_valid&&!dma_owner&&!hdma_owner&&!apu_hold,paced_write,paced_address,paced_wdata,
       hdma_selected,hdma_ready,hdma_rejected,hdma_rdata,hdma_enabled,dma_cp,
       master_tick&&dot_tick&&hcount==0&&vcount==0,
       master_tick&&dot_tick&&hcount==278&&vcount<225,
       pacer_idle&&!dma_block,vblank,hdma_block,hdma_owner,hdma_fault,hdma_tick,
       hdma_valid,hdma_write,hdma_address,hdma_wdata,shared_ready,shared_rejected,shared_rdata,
       restore_all,restore_devices[1546:1131],hdma_restored,hdma_cp);
    snes_console_apu apu(clk,reset,master_tick,shared_valid,shared_write,shared_address,shared_wdata,
       apu_selected,apu_ready,apu_rejected,apu_rdata,apu_fault,frame_open,free_pages,
       aram_valid,aram_write,aram_address,aram_wdata,aram_ready,aram_rdata,apu_busy,pcm_valid,pcm_left,pcm_right,
       restore_all,restore_devices[2282:1547],apu_restored,apu_cp);
endmodule
