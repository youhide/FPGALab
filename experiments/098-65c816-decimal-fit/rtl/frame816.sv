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
    logic [5:0] retired;
    // The expanded CPU uses 123 bits. The composite system checkpoint
    // retains pending IRQ/NMI and CPU wait/stop in distinct bits.
    logic pending_nmi,pending_irq,loop_tail;
    wire [1:0] interrupt_accepted;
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
    wire [127:0] cpu_restore_state=phase==BOOT_RESTORE?INITIAL_CPU:{5'b0,held_restore[157:156],held_restore[152:32]};
    cpu816_interrupt cpu(clk,reset,phase==START,cpu_idle,cpu_done,cpu_fault,bus_valid,bus_write,
        bus_addr,bus_wdata,bus_ready,bus_rdata,cpu_restore_valid,cpu_restore_state,
        cpu_restore_accepted,checkpoint,pending_irq,pending_nmi,interrupt_accepted);
    assign req_ready=phase==IDLE&&!reset;
    assign rsp_valid=phase==RESPONSE&&!reset;
    assign rsp_error=error;
    assign rsp_regs={pending_nmi,pending_irq,checkpoint[122:121],3'b0,checkpoint[120:0],frame};
    assign load_valid=memphase==M_READ_REQ&&!reset;
    assign load_address=held_addr;
    assign load_rsp_ready=memphase==M_READ_WAIT&&!reset;
    assign core_write_valid=memphase==M_WRITE_REQ&&!reset;
    assign core_write_address=held_addr;
    assign core_write_data=merged_word;
    wire ram_address=bus_addr[23:14]==0;
    // This immutable program can mutate exactly two live pages:
    // the page-one stack and the counter/pointer/target words. Do not admit arbitrary
    // writes to a pool sized for two pages per four-frame history.
    wire write_allowed=(bus_addr[23:7]==17'h00003)||(bus_addr[23:4]==20'h00200 && bus_addr[1]==0)||(bus_addr[23:1]==23'h001008);
    wire rom_address=(bus_addr[23:4]==20'h00800)||
        (bus_addr[23:4]==20'h00801)||
        ((bus_addr[23:4]==20'h00810)&&bus_addr[3:0]<=12)||
        ((bus_addr[23:4]==20'h00820)&&bus_addr[3:0]<=12)||
        bus_addr[23:1]==23'h007ff5||bus_addr[23:1]==23'h007ff7||
        bus_addr[23:1]==23'h007ffe;
    function automatic logic[7:0] rom(input logic[23:0] addr);
        case(addr)
            24'h00fffc:rom=0;24'h00fffd:rom=8'h80;
            24'h00ffea:rom=0;24'h00ffeb:rom=8'h82;
            24'h00ffee:rom=0;24'h00ffef:rom=8'h81;
            // CLI; LDA #1999; SED; CLC; ADC #0001; CLD; TCD;
            // LDA #2008/200c; STA dp04;
            // LDA #input; CLC; ADC (dp04); STA (dp04); INC dp10; LDY dp10; INX; SEI;
            // BRA entry. Remote input bit 0 changes the real pointer
            // and the address of the later journaled store.
            24'h008000:rom=8'h58;
            24'h008001:rom=8'ha9;24'h008002:rom=8'h99;24'h008003:rom=8'h19;
            24'h008004:rom=8'hf8;24'h008005:rom=8'h18;
            24'h008006:rom=8'h69;24'h008007:rom=1;24'h008008:rom=0;
            24'h008009:rom=8'hd8;24'h00800a:rom=8'h5b;
            24'h00800b:rom=8'ha9;24'h00800c:rom=inputs[2]?8'h0c:8'h08;24'h00800d:rom=8'h20;
            24'h00800e:rom=8'h85;24'h00800f:rom=8'h04;
            24'h008010:rom=8'ha9;24'h008011:rom={4'b0,inputs};24'h008012:rom=0;
            24'h008013:rom=8'h18;24'h008014:rom=8'h72;24'h008015:rom=8'h04;
            24'h008016:rom=8'h92;24'h008017:rom=8'h04;
            24'h008018:rom=8'he6;24'h008019:rom=8'h10;
            24'h00801a:rom=8'ha4;24'h00801b:rom=8'h10;
            24'h00801c:rom=8'he8;24'h00801d:rom=8'h78;
            24'h00801e:rom=8'h80;24'h00801f:rom=8'he0;
            // IRQ or NMI: PHA; LDA RAM; CLC; ADC #16 or #32;
            // STA RAM; PLA; RTI. A, PC and flags return exactly.
            24'h008100,24'h008200:rom=8'h48;
            24'h008101,24'h008201:rom=8'had;
            24'h008102,24'h008202:rom=0;
            24'h008103,24'h008203:rom=8'h20;
            24'h008104,24'h008204:rom=8'h18;
            24'h008105,24'h008205:rom=8'h69;
            24'h008106:rom=16;24'h008206:rom=32;
            24'h008107,24'h008207:rom=0;
            24'h008108,24'h008208:rom=8'h8d;
            24'h008109,24'h008209:rom=0;
            24'h00810a,24'h00820a:rom=8'h20;
            24'h00810b,24'h00820b:rom=8'h68;
            24'h00810c,24'h00820c:rom=8'h40;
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
            phase<=BOOT;frame<=0;retired<=0;inputs<=0;pending_nmi<=0;pending_irq<=0;loop_tail<=0;held_restore<=0;error<=0;restore_attempted<=0;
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
                    if(core_restore)begin
                        if(restore_regs[155:153]!=0)begin error<=1;phase<=RESPONSE;end
                        else begin held_restore<=restore_regs;restore_attempted<=0;phase<=RESTORE;end
                    end
                    else begin inputs<=core_inputs;retired<=0;phase<=START;end
                end
                START:begin
                    loop_tail<=checkpoint[111:104]==0&&checkpoint[95:80]==16'h801e;
                    phase<=WAIT_STEP;
                end
                WAIT_STEP:begin
                    // Acceptance consumes a pending event, not a sample
                    // of the input that originally scheduled it.
                    if(interrupt_accepted==1)begin pending_irq<=0;loop_tail<=0;end
                    if(interrupt_accepted==2)begin pending_nmi<=0;loop_tail<=0;end
                    if(mem_error||cpu_fault)begin error<=1;phase<=RESPONSE;end
                    else if(cpu_done)begin
                        if(loop_tail&&checkpoint[111:104]==0&&checkpoint[95:80]==16'h8000)begin
                            // Input bits drive events at the *next* frame.
                            pending_irq<=pending_irq|inputs[2];
                            pending_nmi<=pending_nmi|inputs[3];
                            frame<=frame+1;phase<=RESPONSE;
                        end else if(retired==47)begin
                            error<=1;phase<=RESPONSE;
                        end else begin retired<=retired+1;phase<=START;end
                    end
                end
                RESTORE:if(cpu_restore_accepted)begin
                        frame<=held_restore[31:0];
                        pending_nmi<=held_restore[159];pending_irq<=held_restore[158];
                        phase<=RESPONSE;
                    end
                    else if(restore_attempted)begin error<=1;phase<=RESPONSE;end
                    else restore_attempted<=1;
                RESPONSE:if(rsp_ready)phase<=error?TERMINAL:IDLE;
                TERMINAL:phase<=TERMINAL;
                default:phase<=TERMINAL;
            endcase
        end
    end
endmodule
