// Portable synthesizable diagnostic system boundary. The ROM is supplied
// externally; this module exposes only quiescent command and inspection
// interfaces, free from board-specific pins and vendor primitives.
module snes_console_diagnostic_core(
    input logic clk,system_reset,advance,
    input logic cmd_valid,
    input logic [1:0] cmd_op,
    input logic [10:0] cmd_steps,
    input logic [31:0] cmd_target,
    input logic [23:0] cmd_context,
    output logic cmd_ready,cmd_done,cmd_rejected,publish,fault,
    output logic [31:0] published_frame,retained_floor,
    output logic [127:0] published_cpu,
    output logic [2282:0] published_devices,
    output logic [6:0] allocated_pages,
    output logic master_tick,backend_wait,boot_ready,
    output logic [31:0] raster_field,
    output logic [8:0] hcount,vcount,
    output logic force_blank,output logic [3:0] brightness,
    output logic [23:0] bg_map,output logic [11:0] bg_tile,
    output logic [29:0] scroll_x,scroll_y,
    output logic [7:0] bg_mode,output logic [3:0] main_enable,
    output logic rom_valid,
    output logic [21:0] rom_address,
    input logic rom_ready,
    input logic [7:0] rom_rdata,
    input logic inspect_valid,
    input logic [16:0] inspect_address,
    output logic inspect_ready,inspect_done,inspect_rejected,
    output logic [31:0] inspect_data,
    output logic confirmed_pcm_valid,input logic confirmed_pcm_ready,
    output logic signed [15:0] confirmed_pcm_left,confirmed_pcm_right,output logic [31:0] confirmed_pcm_frame,output logic pcm_drained
);
    wire reset=system_reset||!boot_ready;
    logic idle,done,core_fault,core_rejected,restore_accepted,step,restore_valid;
    logic [127:0] cpu_state,restore_cpu;
    logic [2282:0] device_state,restore_devices;
    logic [11:0] pad1,pad2;
    logic frame_open;
    logic idle_master_enable;
    logic ram_valid,ram_write,vram_valid,vram_write,cgram_valid,cgram_write,forced_blank;
    logic [15:0] vram_rdata;logic [14:0] cgram_rdata;
    logic [16:0] ram_address;
    logic [7:0] ram_wdata,cgram_address,ram_rdata;
    logic [14:0] vram_word,cgram_wdata;
    logic [1:0] vram_lanes;
    logic [15:0] vram_wdata;
    logic oam_valid,oam_write,oam_ready;logic [9:0] oam_address;logic [1:0] oam_lanes;logic [15:0] oam_wdata;logic [7:0] oam_rdata;
    logic ram_ready,vram_ready,cgram_ready;
    logic aram_valid,aram_write,aram_ready,pcm_valid;logic signed [15:0] pcm_left,pcm_right;logic [15:0] aram_address;logic [7:0] aram_wdata,aram_rdata;
    wire [7:0] free_pages=8'd64-{1'b0,allocated_pages};
    snes_console_diagnostic_system core(clk,reset,step,advance,idle_master_enable,idle,done,core_fault,core_rejected,
        cpu_state,device_state,restore_valid,restore_cpu,restore_devices,restore_accepted,pad1,pad2,
        frame_open,free_pages,master_tick,backend_wait,raster_field,hcount,vcount,ram_valid,ram_write,
        ram_address,ram_wdata,ram_ready,ram_rdata,rom_valid,rom_address,rom_ready,rom_rdata,
        vram_valid,vram_write,vram_word,vram_lanes,vram_wdata,vram_ready,vram_rdata,cgram_valid,cgram_write,cgram_address,cgram_wdata,cgram_ready,cgram_rdata,
        forced_blank,brightness,bg_map,bg_tile,scroll_x,scroll_y,bg_mode,main_enable,oam_valid,oam_write,oam_address,oam_lanes,oam_wdata,oam_ready,oam_rdata,aram_valid,aram_write,aram_address,aram_wdata,aram_ready,aram_rdata,pcm_valid,pcm_left,pcm_right);
    logic guest_valid,guest_write,guest_conflict,guest_ready,owner_fault;
    logic [15:0] guest_address;logic [3:0] guest_mask;logic [31:0] guest_data,guest_rdata;
    snes_obj_memory_map mapper(ram_valid,ram_write,ram_address,ram_wdata,vram_valid,vram_write,vram_word,vram_lanes,vram_wdata,
        cgram_valid,cgram_write,cgram_address,cgram_wdata,oam_valid,oam_write,oam_address,oam_lanes,oam_wdata,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,ram_ready,vram_ready,cgram_ready,ram_rdata,vram_rdata,cgram_rdata,oam_ready,oam_rdata);
    logic ctl_mem_valid,host_ready,host_done,host_rejected,physical_host_ready,pcm_begin_ready,pcm_fault;
    logic [2:0] ctl_mem_op;
    logic [31:0] ctl_mem_target,host_data,frame;
    logic inspect_active,ctl_ready,controller_fault;
    wire inspect_launch=inspect_valid&&inspect_ready;
    assign inspect_ready=ctl_ready&&!inspect_active&&!cmd_valid&&!fault;
    assign cmd_ready=ctl_ready&&!inspect_active&&!fault;
    assign fault=controller_fault||owner_fault||memory_conflict||pcm_fault;
    assign force_blank=forced_blank;
    assign inspect_data=host_data;
    always_ff @(posedge clk)begin
        if(reset)begin inspect_active<=0;inspect_done<=0;inspect_rejected<=0;end
        else begin
            inspect_done<=0;inspect_rejected<=0;
            if(inspect_launch)inspect_active<=1;
            else if(inspect_active&&host_done)begin inspect_active<=0;inspect_done<=1;inspect_rejected<=host_rejected;end
        end
    end
    // APU requests occur at a virtual tick, before any new CPU/DMA access.
    // Both requests hold until ack; existing CPU mapper has no request
    // while the APU holds virtual time.
    wire memory_conflict=guest_conflict||(aram_valid&&guest_valid);
    wire owner_ready;wire [31:0] owner_rdata;
    assign guest_ready=owner_ready&&!aram_valid;
    assign aram_ready=owner_ready&&aram_valid;
    assign guest_rdata=owner_rdata;
    assign aram_rdata=owner_rdata[aram_address[1:0]*8+:8];
    snes_apu_memory_owner #(.POOL_BITS(6)) owner(clk,system_reset,boot_ready,guest_valid||aram_valid,aram_valid?aram_write:guest_write,memory_conflict,
        aram_valid?17'h0c120+{3'b0,aram_address[15:2]}:{1'b0,guest_address},
        aram_valid?4'b1<<aram_address[1:0]:guest_mask,aram_valid?{4{aram_wdata}}:guest_data,owner_ready,owner_rdata,owner_fault,(ctl_mem_valid&&(ctl_mem_op!=0||pcm_begin_ready))||inspect_launch,
        inspect_launch?3'd6:ctl_mem_op,ctl_mem_target,inspect_address,physical_host_ready,host_done,host_rejected,
        host_data,frame_open,frame,retained_floor,allocated_pages);
    assign host_ready=physical_host_ready&&(!ctl_mem_valid||ctl_mem_op!=0||pcm_begin_ready);
    snes_pcm_sync_history audio_history(clk,reset,frame_open,frame,retained_floor,
       host_done&&!host_rejected&&!inspect_active,ctl_mem_op,pcm_begin_ready,
       pcm_valid,pcm_left,pcm_right,confirmed_pcm_valid,confirmed_pcm_ready,
       confirmed_pcm_left,confirmed_pcm_right,confirmed_pcm_frame,pcm_fault,pcm_drained);
    logic [23:0] context_state;
    assign {pad1,pad2}=context_state;
    snes_voice_controller ctl(clk,reset,cmd_valid&&!inspect_active,cmd_op,cmd_steps,cmd_target,cmd_context,
        ctl_ready,cmd_done,cmd_rejected,controller_fault,publish,published_frame,published_cpu,published_devices,
        step,restore_valid,idle_master_enable,restore_cpu,restore_devices,idle,done,core_fault,core_rejected,restore_accepted,cpu_state,device_state,raster_field,vcount,
        context_state,ctl_mem_valid,ctl_mem_op,ctl_mem_target,host_ready,host_done,host_rejected,owner_fault,
        frame,retained_floor,allocated_pages);
endmodule
