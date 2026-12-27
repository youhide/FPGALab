// Reuse the prior hybrid register coordinator, bounded page pool,
// word-memory arbiter and synchronous RAM without modifying them.
module console816(
    input logic clk,system_reset,
    input logic valid,
    input logic [1:0] op,p1,p2,
    input logic [31:0] correction_frame,confirmed_next,
    input logic correction_player,
    input logic [1:0] correction_input,
    output wire boot_ready,host_ready,done,rejected,fault,publish,
    output wire [159:0] published_regs,
    output wire [31:0] memory_frame,retained_floor,
    output wire [3:0] allocated_pages
);
    localparam logic [159:0] INITIAL = {128'h000400008000000001ff000000000000,32'b0};
    localparam WORDS=4096,DEPTH=WORDS+8*32,ADDR_BITS=$clog2(DEPTH);
    wire reset=system_reset||!boot_ready;
    wire ctrl_ready,ctrl_done,ctrl_rejected,core_req_valid,core_req_ready,core_restore,core_rsp_valid,core_rsp_ready,core_rsp_error;
    wire [3:0] core_inputs;
    wire [159:0] core_restore_regs,core_rsp_regs;
    wire undo_valid,undo_ready,undo_done,undo_rejected,undo_fault;
    wire [1:0] undo_op;
    wire [11:0] undo_address,core_write_address,load_addr;
    wire [31:0] undo_data,undo_target,core_write_data,load_data;
    wire core_write_valid,core_write_ready,core_write_done,core_write_error;
    wire load_valid,load_ready,load_rsp_valid,load_rsp_ready,load_error;
    // Command capture separates 32-bit modular subtraction from
    // validation and controller admission. Keep the accepted confirmation
    // floor and all command fields immutable until the response.
    localparam [1:0] G_IDLE=0,G_CHECK=1,G_DISPATCH=2,G_BUSY=3;
    logic[1:0] gate_phase,held_op,held_p1,held_p2,held_correction_input;
    logic held_correction_player;
    logic[31:0] held_correction_frame,held_floor;
    logic[31:0] retained_age,floor_age,unconfirmed,correction_age;
    logic local_rejected;
    wire[31:0] current=published_regs[31:0];
    // A live history is bounded to four frames. Check the high bits
    // before comparing the small low fields; no wide comparator follows
    // a wide subtraction in the same clock.
    wire floor_valid=retained_age[31:3]==0&&retained_age[2:0]<=4&&
        floor_age[31:3]==0&&floor_age[2:0]<=retained_age[2:0]&&
        unconfirmed[31:3]==0&&unconfirmed[2:0]<=4;
    wire command_allowed=floor_valid&&
        ((held_op==1&&unconfirmed[2:0]<4)||
         (held_op==2&&correction_age[31:2]==0&&correction_age[2:0]<unconfirmed[2:0]));
    assign host_ready=boot_ready&&ctrl_ready&&core_req_ready&&!fault&&!reset&&gate_phase==G_IDLE;
    assign done=ctrl_done||local_rejected;
    assign rejected=ctrl_rejected||local_rejected;
    always @(posedge clk) begin
        if(reset)begin
            gate_phase<=G_IDLE;held_op<=0;held_p1<=0;held_p2<=0;held_correction_input<=0;
            held_correction_player<=0;held_correction_frame<=0;held_floor<=0;
            retained_age<=0;floor_age<=0;unconfirmed<=0;correction_age<=0;local_rejected<=0;
        end else begin
            local_rejected<=0;
            case(gate_phase)
                G_IDLE:if(valid&&host_ready)begin
                    held_op<=op;held_p1<=p1;held_p2<=p2;held_correction_frame<=correction_frame;
                    held_correction_input<=correction_input;held_correction_player<=correction_player;
                    held_floor<=confirmed_next;
                    retained_age<=current-retained_floor;floor_age<=confirmed_next-retained_floor;
                    unconfirmed<=current-confirmed_next;correction_age<=correction_frame-confirmed_next;
                    gate_phase<=G_CHECK;
                end
                G_CHECK:if(command_allowed)gate_phase<=G_DISPATCH;
                    else begin local_rejected<=1;gate_phase<=G_IDLE;end
                G_DISPATCH:if(ctrl_ready&&core_req_ready)gate_phase<=G_BUSY;
                G_BUSY:if(ctrl_done)gate_phase<=G_IDLE;
            endcase
        end
    end
    hybrid_rollback #(.REG_BITS(160),.INITIAL_REGS(INITIAL)) ctrl(clk,reset,gate_phase==G_DISPATCH&&core_req_ready,held_op,held_p1,held_p2,held_correction_frame,
        held_correction_player,held_correction_input,ctrl_ready,ctrl_done,ctrl_rejected,fault,publish,published_regs,
        undo_valid,undo_op,undo_address,undo_data,undo_target,undo_ready,undo_done,undo_rejected,undo_fault,memory_frame,
        core_req_valid,core_req_ready,core_restore,core_inputs,core_restore_regs,core_rsp_valid,core_rsp_ready,
        core_rsp_error,core_rsp_regs,core_write_valid,core_write_ready,core_write_address,core_write_data,
        core_write_done,core_write_error);
    frame816 core(clk,reset,core_req_valid,core_restore,core_inputs,core_restore_regs,core_req_ready,
        core_rsp_valid,core_rsp_error,core_rsp_ready,core_rsp_regs,core_write_valid,core_write_ready,
        core_write_done,core_write_error,core_write_address,core_write_data,load_valid,load_ready,load_rsp_valid,
        load_error,load_rsp_ready,load_addr,load_data);
    wire pool_valid,pool_ready,pool_done,pool_rejected,pool_full,pool_fault,frame_open;
    wire [2:0] pool_op;
    wire [11:0] pool_address;
    wire [31:0] pool_data,pool_target;
    pool_adapter #(.MAX_WRITES(18)) adapter(clk,reset,undo_valid,undo_op,undo_address,undo_data,undo_target,held_floor,
        undo_ready,undo_done,undo_rejected,undo_fault,retained_floor,pool_valid,pool_op,pool_address,pool_data,pool_target,
        pool_ready,pool_done,pool_rejected,pool_fault,pool_full);
    wire a_valid,a_write,a_ready,a_rsp_valid,a_error,a_rsp_ready;
    wire [ADDR_BITS-1:0] a_addr,addr;
    wire [31:0] a_wdata,a_rdata,wdata,rdata;
    wire req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    pooled_undo #(.POOL_BITS(3)) undo(clk,reset,pool_valid,pool_op,pool_address,pool_data,pool_target,
        pool_ready,pool_done,pool_rejected,pool_full,pool_fault,frame_open,memory_frame,retained_floor,allocated_pages,
        a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rdata,a_rsp_ready);
    memory_arbiter #(.ADDR_BITS(ADDR_BITS)) arb(clk,reset,a_valid,a_write,a_addr,a_wdata,
        a_ready,a_rsp_valid,a_error,a_rsp_ready,a_rdata,load_valid,load_addr,load_ready,load_rsp_valid,load_error,
        load_rsp_ready,load_data,req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rsp_ready,rdata);
    console_ram #(.DEPTH(DEPTH),.ADDR_BITS(ADDR_BITS)) mem(clk,system_reset,boot_ready,req_valid,req_write,
        addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
endmodule
