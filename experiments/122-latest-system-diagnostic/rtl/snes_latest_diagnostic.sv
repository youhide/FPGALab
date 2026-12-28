// Board-independent autonomous diagnostic of the latest retained console
// CPU/APU/ARAM/DSP/confirmation path. No physical pin or RBF assertion.
// Original ROM loaded by a synchronous read-only adapter.
module snes_latest_diagnostic #(parameter logic [31:0] EXPECTED_PCM_HASH=32'hff063663)(
 input logic clk,reset,
 output logic passed,failed,output logic [31:0] pcm_hash,state_hash,
 output logic [15:0] boot_slices,nonzero_samples,total_samples,
 output logic [31:0] physical_checks,virtual_ticks);
 localparam WAIT_BOOT=0,BOOT_ADV=1,BOOT_RELEASE=2,BOOT_DRAIN=3,SPEC1=4,SPEC2=5,SCAN0=6,REWIND0=7,
 SILENT1=8,SILENT2=9,REWIND1=10,PLAY1=11,PLAY2=12,SCAN1=13,CONFIRM=14,DRAIN=15,FINISHED=16;
 logic [4:0] phase;logic awaiting,inspect_await;
 logic [127:0] saved_cpu;logic [2282:0] saved_devices;
 logic [31:0] boot_frame,scan_hash;
 logic [16:0] scan_address;
 logic [7:0] rom[0:32767];logic rom_rsp;logic [7:0] rom_rdata;
 initial $readmemh("voice.hex",rom);
 wire boot_ready,rom_valid;wire [21:0] rom_address;wire rom_ready=rom_rsp&&rom_valid;
 always_ff @(posedge clk)begin
  if(reset)begin rom_rsp<=0;rom_rdata<=0;end
  else if(rom_ready)rom_rsp<=0;
  else if(rom_valid&&!rom_rsp)begin rom_rdata<=rom[rom_address[14:0]];rom_rsp<=1;end
 end
 wire cmd_ready,cmd_done,cmd_rejected,publish,fault,master_tick,backend_wait;
 wire [31:0] published_frame,retained_floor,raster_field;
 wire [127:0] published_cpu;wire [2282:0] published_devices;
 wire [6:0] allocated_pages;wire [8:0] hcount,vcount;
 wire force_blank;wire [3:0] brightness;wire [23:0] bg_map;wire [11:0] bg_tile;
 wire [29:0] scroll_x,scroll_y;wire [7:0] bg_mode;wire [3:0] main_enable;
 wire inspect_ready,inspect_done,inspect_rejected;wire [31:0] inspect_data;
 wire pcm_valid,pcm_drained;wire signed [15:0] pcm_left,pcm_right;wire [31:0] pcm_frame;
 wire command_phase=phase==BOOT_ADV||phase==BOOT_RELEASE||phase==SPEC1||phase==SPEC2||phase==REWIND0||
    phase==SILENT1||phase==SILENT2||phase==REWIND1||phase==PLAY1||phase==PLAY2||phase==CONFIRM;
 wire cmd_valid=command_phase&&!awaiting&&cmd_ready&&!failed&&!passed;
 wire [1:0] cmd_op=phase==BOOT_ADV?0:(phase==BOOT_RELEASE||phase==CONFIRM)?2:(phase==REWIND0||phase==REWIND1)?1:3;
 wire [10:0] cmd_steps=phase==BOOT_ADV?64:1024;
 wire [31:0] cmd_target=phase==REWIND0||phase==REWIND1?boot_frame:published_frame;
 wire [23:0] cmd_context=phase==SPEC1||phase==PLAY1?24'h800000:24'b0;
 wire inspect_valid=(phase==SCAN0||phase==SCAN1)&&!inspect_await&&inspect_ready&&!failed;
 snes_console_diagnostic_core core(clk,reset,1'b1,cmd_valid,cmd_op,cmd_steps,cmd_target,cmd_context,
  cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,published_cpu,published_devices,
  allocated_pages,master_tick,backend_wait,boot_ready,raster_field,hcount,vcount,force_blank,brightness,
  bg_map,bg_tile,scroll_x,scroll_y,bg_mode,main_enable,rom_valid,rom_address,rom_ready,rom_rdata,
  inspect_valid,scan_address,inspect_ready,inspect_done,inspect_rejected,inspect_data,
  pcm_valid,1'b1,pcm_left,pcm_right,pcm_frame,pcm_drained);
 wire [31:0] next_scan_hash={scan_hash[26:0],scan_hash[31:27]}^inspect_data;
 wire [31:0] next_pcm_hash={pcm_hash[26:0],pcm_hash[31:27]}^{pcm_left,pcm_right};
 task automatic fail;begin failed<=1;passed<=0;phase<=FINISHED;end endtask
 task automatic start_scan(input [4:0] next);
 begin phase<=next;scan_address<=0;scan_hash<=32'h31415926;inspect_await<=0;end endtask
 always_ff @(posedge clk)begin
  if(reset)begin
   passed<=0;failed<=0;phase<=WAIT_BOOT;awaiting<=0;inspect_await<=0;saved_cpu<=0;saved_devices<=0;
   boot_frame<=0;scan_hash<=0;scan_address<=0;pcm_hash<=32'h6c616231;state_hash<=0;
   boot_slices<=0;nonzero_samples<=0;total_samples<=0;physical_checks<=0;virtual_ticks<=0;
  end else if(!passed&&!failed)begin
   if(master_tick)virtual_ticks<=virtual_ticks+1'b1;
   if(fault)fail();
   else begin
    if(pcm_valid)begin
     total_samples<=total_samples+1'b1;
     if((retained_floor-pcm_frame)==0||(retained_floor-pcm_frame)>8)fail();
     if(pcm_left!=0||pcm_right!=0)begin
      if(phase!=CONFIRM&&phase!=DRAIN)fail();
      else begin pcm_hash<=next_pcm_hash;nonzero_samples<=nonzero_samples+1'b1;end
     end
    end
    if(cmd_valid)awaiting<=1;
    if(inspect_valid)inspect_await<=1;
    if(awaiting&&cmd_done)begin
     awaiting<=0;
     if(cmd_rejected)fail();
     else case(phase)
      BOOT_ADV:begin boot_slices<=boot_slices+1'b1;if(boot_slices>=200)fail();else phase<=BOOT_RELEASE;end
      BOOT_RELEASE:phase<=BOOT_DRAIN;
      SPEC1:phase<=SPEC2;
      SPEC2:begin saved_cpu<=published_cpu;saved_devices<=published_devices;start_scan(SCAN0);end
      REWIND0:phase<=SILENT1;
      SILENT1:phase<=SILENT2;
      SILENT2:phase<=REWIND1;
      REWIND1:phase<=PLAY1;
      PLAY1:phase<=PLAY2;
      PLAY2:if(published_cpu!=saved_cpu||published_devices!=saved_devices)fail();else start_scan(SCAN1);
      CONFIRM:phase<=DRAIN;
      default:fail();
     endcase
    end
    if(inspect_await&&inspect_done)begin
     inspect_await<=0;physical_checks<=physical_checks+1'b1;
     if(inspect_rejected)fail();
     else begin scan_hash<=next_scan_hash;
      if(scan_address==17'd65823)begin
       if(phase==SCAN0)begin state_hash<=next_scan_hash;phase<=REWIND0;end
       else if(next_scan_hash!=state_hash)fail();
       else phase<=CONFIRM;
      end else scan_address<=scan_address+1'b1;
     end
    end
    case(phase)
     WAIT_BOOT:if(boot_ready&&cmd_ready)phase<=BOOT_ADV;
     BOOT_DRAIN:if(pcm_drained)begin if(published_cpu[121])begin boot_frame<=published_frame;phase<=SPEC1;end else phase<=BOOT_ADV;end
     DRAIN:if(pcm_drained)begin
      if(nonzero_samples==66&&pcm_hash==EXPECTED_PCM_HASH&&physical_checks==131648&&boot_slices==105)begin passed<=1;phase<=FINISHED;end
      else fail();
     end
     default:;
    endcase
   end
  end
 end
endmodule
