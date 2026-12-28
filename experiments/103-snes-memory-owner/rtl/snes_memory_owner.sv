// Canonical 32-bit word location and lane mapping of separate device memories.
// All aliases of WRAM have already resolved to a physical byte address.
module snes_memory_map(
    input logic ram_valid,ram_write,
    input logic [16:0] ram_address,
    input logic [7:0] ram_wdata,
    input logic vram_valid,
    input logic [14:0] vram_word,
    input logic [1:0] vram_lanes,
    input logic [15:0] vram_wdata,
    input logic cgram_valid,
    input logic [7:0] cgram_address,
    input logic [14:0] cgram_wdata,
    output logic valid,write,conflict,
    output logic [15:0] word_address,
    output logic [3:0] mask,
    output logic [31:0] data,
    input logic ready,
    input logic [31:0] rdata,
    output logic ram_ready,vram_ready,cgram_ready,
    output logic [7:0] ram_rdata
);
    assign conflict=(ram_valid&&vram_valid)||(ram_valid&&cgram_valid)||(vram_valid&&cgram_valid);
    assign valid=(ram_valid||vram_valid||cgram_valid)&&!conflict;
    assign ram_ready=ram_valid&&ready&&!conflict;
    assign vram_ready=vram_valid&&ready&&!conflict;
    assign cgram_ready=cgram_valid&&ready&&!conflict;
    assign ram_rdata=rdata[ram_address[1:0]*8+:8];
    always_comb begin
        word_address=0;mask=0;data=0;write=0;
        if(ram_valid) begin
            word_address={1'b0,ram_address[16:2]};mask=4'b1<<ram_address[1:0];
            data={4{ram_wdata}};write=ram_write;
        end else if(vram_valid) begin
            word_address=16'h8000+{2'b0,vram_word[14:1]};
            mask={2'b0,vram_lanes}<<(vram_word[0]?2:0);
            data={2{vram_wdata}};write=1;
        end else if(cgram_valid) begin
            word_address=16'hc000+{9'b0,cgram_address[7:1]};
            mask=cgram_address[0]?4'b1100:4'b0011;
            data={2{1'b0,cgram_wdata}};write=1;
        end
    end
endmodule

// One serialized word owner. A masked write reads old data, merges byte
// lanes then commits through the existing before-image pool. Guest ack
// is issued only after the journal and live write have both succeeded.
// A refused or failed guest write latches quarantine; no false ack.
module snes_memory_owner #(
    parameter integer POOL_BITS=5
)(
    input logic clk,system_reset,
    output logic boot_ready,
    input logic guest_valid,guest_write,guest_conflict,
    input logic [15:0] guest_address,
    input logic [3:0] guest_mask,
    input logic [31:0] guest_data,
    output logic guest_ready,
    output logic [31:0] guest_rdata,
    output logic fault,
    input logic host_valid,
    input logic [2:0] host_op,
    input logic [31:0] host_target,
    input logic [15:0] host_address,
    output logic host_ready,host_done,host_rejected,
    output logic [31:0] host_data,
    output wire frame_open,
    output wire [31:0] frame,retained_floor,
    output wire [POOL_BITS:0] allocated_pages
);
    localparam MEMORY_BITS=16,PAGE_BITS=5,WORDS=49280;
    localparam DEPTH=WORDS+(1<<POOL_BITS)*(1<<PAGE_BITS),ADDR_BITS=$clog2(DEPTH);
    localparam IDLE=0,READ_REQ=1,READ_RSP=2,POOL_REQ=3,POOL_RSP=4,GUEST_ACK=5,QUARANTINE=6;
    logic [2:0] phase;
    logic owner_guest,held_write;
    logic [2:0] held_op;
    logic [15:0] held_address;
    logic [3:0] held_mask;
    logic [31:0] held_data,held_target,merged;
    wire reset=system_reset||!boot_ready;
    wire pool_ready,pool_done,pool_rejected,pool_full,pool_fault;
    wire pvalid,pwrite,pready,prsp,perror,prspready;
    wire [ADDR_BITS-1:0] paddr,addr;
    wire [31:0] pwdata,wdata,rdata;
    wire mvalid,mwrite,mready,mrsp,merror,mrspready;
    wire pool_owner=phase==POOL_REQ||phase==POOL_RSP;
    wire [31:0] expanded_mask={{8{held_mask[3]}},{8{held_mask[2]}},{8{held_mask[1]}},{8{held_mask[0]}}};
    assign host_ready=phase==IDLE&&!guest_valid&&!guest_conflict&&!reset;
    assign guest_ready=phase==GUEST_ACK&&!reset;
    assign fault=phase==QUARANTINE||pool_fault;
    assign mvalid=pool_owner?pvalid:phase==READ_REQ;
    assign mwrite=pool_owner&&pwrite;
    assign addr=pool_owner?paddr:ADDR_BITS'(held_address);
    assign wdata=pool_owner?pwdata:0;
    assign mrspready=pool_owner?prspready:phase==READ_RSP;
    assign pready=pool_owner&&mready;
    assign prsp=pool_owner&&mrsp;
    assign perror=merror;
    pooled_undo #(.MEMORY_BITS(MEMORY_BITS),.PAGE_BITS(PAGE_BITS),.POOL_BITS(POOL_BITS),.WORDS(WORDS),.DEPTH(DEPTH),.ADDR_BITS(ADDR_BITS)) pool(
        clk,reset,phase==POOL_REQ,held_op,held_address,merged,held_target,pool_ready,pool_done,
        pool_rejected,pool_full,pool_fault,frame_open,frame,retained_floor,allocated_pages,
        pvalid,pwrite,paddr,pwdata,pready,prsp,perror,rdata,prspready);
    console_ram #(.WORDS(WORDS),.DEPTH(DEPTH),.ADDR_BITS(ADDR_BITS)) memory(
        clk,system_reset,boot_ready,mvalid,mwrite,addr,wdata,mready,mrsp,merror,rdata,mrspready);
    always_ff @(posedge clk)begin
        if(reset)begin phase<=IDLE;owner_guest<=0;held_write<=0;held_op<=0;held_address<=0;
            held_mask<=0;held_data<=0;held_target<=0;merged<=0;guest_rdata<=0;host_data<=0;
            host_done<=0;host_rejected<=0;
        end else begin
            host_done<=0;host_rejected<=0;
            case(phase)
            IDLE:if(guest_conflict)phase<=QUARANTINE;
                else if(guest_valid)begin
                    if(guest_address>=16'hc080||
                       (guest_write&&(!frame_open||guest_mask==0)))phase<=QUARANTINE;
                    else begin owner_guest<=1;held_write<=guest_write;held_address<=guest_address;
                        held_mask<=guest_mask;held_data<=guest_data;held_op<=1;held_target<=0;phase<=READ_REQ;
                    end
                end else if(host_valid)begin
                    owner_guest<=0;held_write<=0;held_address<=host_address;held_op<=host_op;held_target<=host_target;
                    if(host_op==6&&host_address<16'hc080)phase<=READ_REQ;
                    else if(host_op==0||host_op==2||host_op==3||host_op==4||host_op==5)phase<=POOL_REQ;
                    else begin host_done<=1;host_rejected<=1;end
                end
            READ_REQ:if(mready)phase<=READ_RSP;
            READ_RSP:if(mrsp)begin
                if(merror)begin host_done<=!owner_guest;host_rejected<=!owner_guest;phase<=QUARANTINE;end
                else if(!owner_guest)begin host_data<=rdata;host_done<=1;phase<=IDLE;end
                else if(!held_write)begin guest_rdata<=rdata;phase<=GUEST_ACK;end
                else begin merged<=(rdata&~expanded_mask)|(held_data&expanded_mask);phase<=POOL_REQ;end
            end
            POOL_REQ:if(pool_ready)phase<=POOL_RSP;
            POOL_RSP:if(pool_done)begin
                if(pool_fault||owner_guest&&pool_rejected)phase<=QUARANTINE;
                else if(owner_guest)phase<=GUEST_ACK;
                else begin host_done<=1;host_rejected<=pool_rejected;phase<=IDLE;end
            end
            GUEST_ACK:phase<=IDLE;
            default:phase<=QUARANTINE;
            endcase
        end
    end
endmodule
