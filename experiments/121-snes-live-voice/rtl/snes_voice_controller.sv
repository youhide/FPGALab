// Bounded instruction slices, NOT video frames or 5A22 master-clock timing.
// Reserve four CPU-write pages plus the full 32-byte DMA worst case
// before starting a boundary step. cpu_idle includes drained DMA/pacer.
module snes_voice_controller #(parameter integer POOL_BITS=6)(
    input logic clk,reset,
    input logic cmd_valid,
    input logic [1:0] cmd_op, // 0 advance, 1 rewind, 2 confirm/release-before
    input logic [10:0] cmd_steps,
    input logic [31:0] cmd_target,
    input logic [23:0] cmd_context,
    output logic cmd_ready,cmd_done,cmd_rejected,fault,publish,
    output logic [31:0] published_frame,
    output logic [127:0] published_cpu,
    output logic [2282:0] published_devices,
    // CPU/device interface.
    output logic cpu_step,cpu_restore,idle_master_enable,
    output logic [127:0] restore_cpu,
    output logic [2282:0] restore_devices,
    input logic cpu_idle,cpu_done,cpu_fault,cpu_rejected,cpu_restored,
    input logic [127:0] cpu_state,
    input logic [2282:0] device_state,
    input logic [31:0] raster_field,
    input logic [8:0] vcount,
    output logic [23:0] context_state,
    // Memory owner administrative interface.
    output logic mem_valid,
    output logic [2:0] mem_op,
    output logic [31:0] mem_target,
    input logic mem_ready,mem_done,mem_rejected,mem_fault,
    input logic [31:0] memory_frame,retained_floor,
    input logic [POOL_BITS:0] allocated_pages
);
    localparam INIT=0,IDLE=1,ISSUE=2,WAIT_MEM=3,APPLY_CONTEXT=4,START=5,
        WAIT_CPU=6,RESTORE=7,WAIT_RESTORE=8,FAULTED=9,WAIT_VBLANK=10;
    localparam [2:0] BEGIN_FRAME=0,END_FRAME=2,REWIND=3,ABORT=4,RELEASE=5;
    logic [3:0] phase;
    logic [10:0] remaining;
    logic field_mode,field_started;
    logic [31:0] target_field;
    wire at_target=raster_field==target_field&&vcount>=225;
    logic [23:0] next_context;
    logic [31:0] snapshot_tag[0:7];
    logic [127:0] snapshot_cpu[0:7];
    logic [2282:0] snapshot_devices[0:7];
    logic [23:0] snapshot_context[0:7];
    logic [7:0] snapshot_valid;
    logic [31:0] restore_frame;
    logic restoring_abort;
    wire [31:0] age=published_frame-retained_floor;
    wire [31:0] target_age=cmd_target-retained_floor;
    wire target_in_range=age<=4&&target_age<=age;
    wire target_snapshot=snapshot_valid[cmd_target[2:0]]&&snapshot_tag[cmd_target[2:0]]==cmd_target;
    assign cmd_ready=phase==IDLE&&cpu_idle&&mem_ready&&!reset&&!fault;
    assign fault=phase==FAULTED||cpu_fault||cpu_rejected||mem_fault;
    assign cpu_step=phase==START&&remaining!=0&&allocated_pages<=((1<<POOL_BITS)-36)&&cpu_idle&&
        !(field_mode&&field_started&&cpu_state[121]);
    assign idle_master_enable=phase==WAIT_VBLANK&&!at_target&&cpu_idle;
    assign cpu_restore=phase==RESTORE;
    assign mem_valid=phase==ISSUE;
    task automatic snapshot(input logic [31:0] frame_number);
      begin
        snapshot_valid[frame_number[2:0]]<=1;snapshot_tag[frame_number[2:0]]<=frame_number;
        snapshot_cpu[frame_number[2:0]]<=cpu_state;
        snapshot_devices[frame_number[2:0]]<=device_state;
        snapshot_context[frame_number[2:0]]<=context_state;
      end
    endtask
    task automatic issue(input logic [2:0] op,input logic [31:0] target);
      begin mem_op<=op;mem_target<=target;phase<=ISSUE;end
    endtask
    task automatic select_restore(input logic [31:0] destination,input logic aborted);
      begin
        restore_frame<=destination;restoring_abort<=aborted;
        restore_cpu<=snapshot_cpu[destination[2:0]];
        restore_devices<=snapshot_devices[destination[2:0]];
        context_state<=snapshot_context[destination[2:0]];
        phase<=RESTORE;
      end
    endtask
    always_ff @(posedge clk)begin
        if(reset)begin
            phase<=INIT;published_frame<=0;published_cpu<=0;published_devices<=0;
            snapshot_valid<=0;cmd_done<=0;cmd_rejected<=0;publish<=0;
            mem_op<=0;mem_target<=0;remaining<=0;next_context<=0;field_mode<=0;field_started<=0;target_field<=0;
            context_state<=0;restore_cpu<=0;restore_devices<=0;
            restore_frame<=0;restoring_abort<=0;
        end else begin
            cmd_done<=0;cmd_rejected<=0;publish<=0;
            if(cpu_fault||cpu_rejected||mem_fault)phase<=FAULTED;
            else case(phase)
            INIT:if(cpu_idle&&mem_ready)begin
                if(memory_frame!=0)phase<=FAULTED;
                else begin snapshot(0);published_cpu<=cpu_state;published_devices<=device_state;phase<=IDLE;end
            end
            IDLE:if(cmd_valid&&cmd_ready)begin
                if(cmd_op==0&&cmd_steps!=0&&cmd_steps<=64&&age<4)begin
                    field_mode<=0;field_started<=0;
                    remaining<=cmd_steps;next_context<=cmd_context;issue(BEGIN_FRAME,published_frame);
                end else if(cmd_op==3&&cmd_steps!=0&&cmd_steps<=1024&&cpu_state[121]&&age<4)begin
                    field_mode<=1;field_started<=0;
                    target_field<=raster_field+(vcount>=225?32'd1:32'd0);
                    remaining<=cmd_steps;next_context<=cmd_context;issue(BEGIN_FRAME,published_frame);
                end else if(cmd_op==1&&target_in_range&&target_snapshot)begin
                    issue(REWIND,cmd_target);
                end else if(cmd_op==2&&target_in_range)issue(RELEASE,cmd_target);
                else begin cmd_done<=1;cmd_rejected<=1;end
            end
            ISSUE:if(mem_ready)phase<=WAIT_MEM;
            WAIT_MEM:if(mem_done)begin
                if(mem_rejected)begin
                    if(mem_op==BEGIN_FRAME||mem_op==REWIND||mem_op==RELEASE)begin cmd_done<=1;cmd_rejected<=1;phase<=IDLE;end
                    else phase<=FAULTED;
                end else case(mem_op)
                BEGIN_FRAME:begin context_state<=next_context;phase<=APPLY_CONTEXT;end
                END_FRAME:begin
                    if(memory_frame!=published_frame+1)phase<=FAULTED;
                    else begin snapshot(memory_frame);published_frame<=memory_frame;published_cpu<=cpu_state;
                        published_devices<=device_state;publish<=1;cmd_done<=1;phase<=IDLE;end
                end
                REWIND:if(memory_frame==mem_target)select_restore(mem_target,0);else phase<=FAULTED;
                ABORT:if(memory_frame==published_frame)select_restore(published_frame,1);else phase<=FAULTED;
                RELEASE:begin cmd_done<=1;phase<=IDLE;end
                default:phase<=FAULTED;
                endcase
            end
            APPLY_CONTEXT:phase<=field_mode?WAIT_VBLANK:START;
            WAIT_VBLANK:if(!cpu_state[121])phase<=FAULTED;else if(at_target)phase<=START;
            START:if(!cpu_idle)begin end
                  else if(field_mode&&field_started&&cpu_state[121])issue(END_FRAME,published_frame);
                  else if(remaining==0)issue(field_mode?ABORT:END_FRAME,published_frame);
                  else if(allocated_pages>((1<<POOL_BITS)-36))issue(ABORT,published_frame);
                  else if(cpu_idle)phase<=WAIT_CPU;
            WAIT_CPU:if(cpu_done)begin
                remaining<=remaining-1'b1;
                if(field_mode&&!field_started&&cpu_state[121])issue(ABORT,published_frame);
                else begin field_started<=1;phase<=START;end
            end
            RESTORE:phase<=WAIT_RESTORE;
            WAIT_RESTORE:if(cpu_restored)begin
                if(restoring_abort)begin cmd_done<=1;cmd_rejected<=1;phase<=IDLE;end
                else begin
                    published_frame<=restore_frame;published_cpu<=cpu_state;published_devices<=device_state;
                    publish<=1;cmd_done<=1;phase<=IDLE;
                end
            end else phase<=FAULTED;
            default:phase<=FAULTED;
            endcase
        end
    end
endmodule
