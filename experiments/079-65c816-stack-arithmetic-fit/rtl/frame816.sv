// Adapt the instruction-stepped CPU to the existing hybrid rollback
// interface. Byte stores become acknowledged word read/modify/writes;
// the live RAM has no unjournaled CPU write path.
module frame816 (
    input logic clk,reset,
    input logic req_valid,core_restore,
    input logic [3:0] core_inputs,
    input logic [159:0] restore_regs,
    output wire req_ready,
    output wire rsp_valid,rsp_error,
    input logic rsp_ready,
    output wire [159:0] rsp_regs,
    output wire core_write_valid,
    input logic core_write_ready,core_write_done,core_write_error,
    output wire [11:0] core_write_address,
    output wire [31:0] core_write_data,
    output wire load_valid,
    input logic load_ready,load_rsp_valid,load_error,
    output wire load_rsp_ready,
    output wire [11:0] load_address,
    input logic [31:0] load_data
);
    localparam logic [127:0] INITIAL_CPU = 128'h000400008000000001ff000000000000;
    localparam [2:0] BOOT=0,BOOT_RESTORE=1,IDLE=2,START=3,WAIT_STEP=4,RESTORE=5,RESPONSE=6,TERMINAL=7;
    localparam [2:0] M_IDLE=0,M_READ_REQ=1,M_READ_WAIT=2,M_WRITE_REQ=3,M_WRITE_WAIT=4,M_ACK=5,M_FAIL=6;
    logic [2:0] phase,memphase;
    logic [31:0] frame;
    logic [4:0] retired;
    logic [3:0] inputs;
    logic [159:0] held_restore;
    logic error,mem_error,restore_attempted;
    logic [11:0] held_addr;
    logic [1:0] lane;
    logic held_write;
    logic [7:0] held_byte,read_byte;
    logic [31:0] merged_word;
    wire cpu_idle,cpu_done,cpu_fault,cpu_restore_accepted;
    wire bus_valid,bus_write;
    wire [23:0] bus_addr;
    wire [7:0] bus_wdata;
    logic bus_ready;
    logic [7:0] bus_rdata;
    wire [127:0] checkpoint;
    wire cpu_restore_valid=(phase==BOOT_RESTORE||phase==RESTORE);
    wire [127:0] cpu_restore_state=phase==BOOT_RESTORE?INITIAL_CPU:held_restore[159:32];
    cpu816 cpu(clk,reset,phase==START,cpu_idle,cpu_done,cpu_fault,bus_valid,bus_write,
        bus_addr,bus_wdata,bus_ready,bus_rdata,cpu_restore_valid,cpu_restore_state,
        cpu_restore_accepted,checkpoint);
    assign req_ready=phase==IDLE&&!reset;
    assign rsp_valid=phase==RESPONSE&&!reset;
    assign rsp_error=error;
    assign rsp_regs={checkpoint,frame};
    assign load_valid=memphase==M_READ_REQ&&!reset;
    assign load_address=held_addr;
    assign load_rsp_ready=memphase==M_READ_WAIT&&!reset;
    assign core_write_valid=memphase==M_WRITE_REQ&&!reset;
    assign core_write_address=held_addr;
    assign core_write_data=merged_word;
    wire ram_address=bus_addr[23:14]==0;
    // This immutable program can mutate exactly two live pages:
    // the page-one stack and the accumulator word. Do not admit arbitrary
    // writes to a pool sized for two pages per four-frame history.
    wire write_allowed=(bus_addr[23:7]==17'h00003)||(bus_addr[23:1]==23'h001000);
    // Exact disjoint ROM windows; the unused trap byte is intentionally
    // present so a wrong branch fails rather than silently continuing.
    wire rom_address=((bus_addr[23:4]==20'h00800)&&bus_addr[3:0]<=8)||
        ((bus_addr[23:4]==20'h00810)&&bus_addr[3:0]<=8)||
        ((bus_addr[23:5]==19'h00c80)&&bus_addr[4:0]<=18)||
        (bus_addr[23:1]==23'h007ffe);
    function automatic logic[7:0] rom(input logic[23:0] addr);
        case(addr)
            24'h00fffc:rom=0;24'h00fffd:rom=8'h80;
            // Bank 0: JSR helper; LDA committed RAM; INX; BRA entry.
            24'h008000:rom=8'h20;24'h008001:rom=0;24'h008002:rom=8'h81;
            24'h008003:rom=8'had;24'h008004:rom=0;24'h008005:rom=8'h20;
            24'h008006:rom=8'he8;24'h008007:rom=8'h80;24'h008008:rom=8'hf7;
            // Helper: PHX; PHA; JSL bank 1; PLA; PLX; RTS.
            24'h008100:rom=8'hda;24'h008101:rom=8'h48;
            24'h008102:rom=8'h22;24'h008103:rom=0;24'h008104:rom=8'h90;24'h008105:rom=1;
            24'h008106:rom=8'h68;24'h008107:rom=8'hfa;24'h008108:rom=8'h60;
            // Bank 1: LDA RAM; SEC; SBC #input; CMP #0; BCS skip trap;
            // PHA; PLA; STA RAM; RTL. Subtraction and comparison exercise
            // the expanded CPU; a wrong branch enters an unsupported opcode.
            24'h019000:rom=8'had;24'h019001:rom=0;24'h019002:rom=8'h20;
            24'h019003:rom=8'h38;24'h019004:rom=8'he9;
            24'h019005:rom={4'b0,inputs};24'h019006:rom=0;
            24'h019007:rom=8'hc9;24'h019008:rom=0;24'h019009:rom=0;
            24'h01900a:rom=8'hb0;24'h01900b:rom=1;24'h01900c:rom=8'hff;
            24'h01900d:rom=8'h48;24'h01900e:rom=8'h68;
            24'h01900f:rom=8'h8d;24'h019010:rom=0;24'h019011:rom=8'h20;
            24'h019012:rom=8'h6b;
            default:rom=8'hff;
        endcase
    endfunction
    always @* begin
        bus_ready=0;bus_rdata=0;
        if(memphase==M_ACK)begin
            bus_ready=1;bus_rdata=read_byte;
        end
    end
    always @(posedge clk)begin
        if(reset)begin
            phase<=BOOT;frame<=0;retired<=0;inputs<=0;held_restore<=0;error<=0;restore_attempted<=0;
            memphase<=M_IDLE;mem_error<=0;held_addr<=0;lane<=0;held_write<=0;
            held_byte<=0;read_byte<=0;merged_word<=0;
        end else begin
            case(memphase)
                M_IDLE:if(bus_valid)begin
                    if(ram_address&&(!bus_write||write_allowed))begin
                        held_addr<=bus_addr[13:2];lane<=bus_addr[1:0];
                        held_write<=bus_write;held_byte<=bus_wdata;memphase<=M_READ_REQ;
                    end else if(rom_address&&!bus_write)begin
                        // Isolate program decode from CPU register update.
                        // The instruction request stays stable until M_ACK.
                        read_byte<=rom(bus_addr);memphase<=M_ACK;
                    end else begin mem_error<=1;memphase<=M_FAIL;end
                end
                M_READ_REQ:if(load_ready)memphase<=M_READ_WAIT;
                M_READ_WAIT:if(load_rsp_valid)begin
                    if(load_error)begin mem_error<=1;memphase<=M_FAIL;end
                    else if(held_write)begin
                        merged_word<=(load_data&~(32'hff<<(lane*8)))|({24'b0,held_byte}<<(lane*8));
                        memphase<=M_WRITE_REQ;
                    end else begin read_byte<=8'(load_data>>(lane*8));memphase<=M_ACK;end
                end
                M_WRITE_REQ:if(core_write_ready)memphase<=M_WRITE_WAIT;
                M_WRITE_WAIT:if(core_write_done)begin
                    if(core_write_error)begin mem_error<=1;memphase<=M_FAIL;end
                    else memphase<=M_ACK;
                end
                M_ACK:memphase<=M_IDLE;
                M_FAIL:memphase<=M_FAIL;
                default:begin mem_error<=1;memphase<=M_FAIL;end
            endcase
            case(phase)
                BOOT:if(cpu_idle)begin restore_attempted<=0;phase<=BOOT_RESTORE;end
                BOOT_RESTORE:if(cpu_restore_accepted)phase<=IDLE;
                    else if(restore_attempted)begin error<=1;phase<=TERMINAL;end
                    else restore_attempted<=1;
                IDLE:if(req_valid)begin
                    if(core_restore)begin held_restore<=restore_regs;restore_attempted<=0;phase<=RESTORE;end
                    else begin inputs<=core_inputs;retired<=0;phase<=START;end
                end
                START:phase<=WAIT_STEP;
                WAIT_STEP:if(mem_error||cpu_fault)begin error<=1;phase<=RESPONSE;end
                    else if(cpu_done)begin
                        if(retired==18)begin frame<=frame+1;phase<=RESPONSE;end
                        else begin retired<=retired+1;phase<=START;end
                    end
                RESTORE:if(cpu_restore_accepted)begin frame<=held_restore[31:0];phase<=RESPONSE;end
                    else if(restore_attempted)begin error<=1;phase<=RESPONSE;end
                    else restore_attempted<=1;
                RESPONSE:if(rsp_ready)phase<=error?TERMINAL:IDLE;
                TERMINAL:phase<=TERMINAL;
                default:phase<=TERMINAL;
            endcase
        end
    end
endmodule
