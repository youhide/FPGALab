// Word-stream checkpoint storage with one shared copy-on-write staging bank.
// External memory: exactly one outstanding word transaction, each acknowledged.
module checkpoint_store #(
    parameter integer SLOTS=4,
    parameter integer WORDS=4096,
    parameter integer SLOT_BITS=$clog2(SLOTS),
    parameter integer BANK_BITS=$clog2(SLOTS+1),
    parameter integer INDEX_BITS=$clog2(WORDS),
    parameter integer ADDR_BITS=$clog2((SLOTS+1)*WORDS)
)(
    input logic clk,reset,
    input logic cmd_valid,cmd_write,
    input logic [SLOT_BITS-1:0] cmd_slot,
    input logic [31:0] cmd_tag,
    output wire cmd_ready,
    input logic abort,
    output logic done,failed,
    input logic in_valid,
    input logic [31:0] in_word,
    output wire in_ready,
    output wire out_valid,
    output logic [31:0] out_word,out_tag,
    input logic out_ready,
    output wire mem_req_valid,
    output wire mem_req_write,
    output wire [ADDR_BITS-1:0] mem_addr,
    output wire [31:0] mem_wdata,
    input logic mem_req_ready,
    input logic mem_rsp_valid,mem_rsp_error,
    input logic [31:0] mem_rdata,
    output wire mem_rsp_ready
);
    localparam[2:0] IDLE=0,WRITE_IN=1,REQUEST=2,WAIT_RESPONSE=3,READ_OUT=4;
    logic[2:0] phase;
    logic[BANK_BITS-1:0] banks[0:SLOTS-1],free_bank,active_bank;
    logic[SLOTS-1:0] occupied;
    logic[31:0] tags[0:SLOTS-1],new_tag,write_word;
    logic[SLOT_BITS-1:0] active_slot;
    logic[INDEX_BITS-1:0] word_index;
    logic writing,cancelled;
    integer i;
    assign cmd_ready=phase==IDLE&&!reset;
    assign in_ready=phase==WRITE_IN&&!abort&&!reset;
    assign out_valid=phase==READ_OUT&&!abort&&!reset;
    assign mem_req_valid=phase==REQUEST&&!abort&&!reset;
    assign mem_req_write=writing;
    assign mem_addr=ADDR_BITS'(active_bank*WORDS+word_index);
    assign mem_wdata=write_word;
    assign mem_rsp_ready=phase==WAIT_RESPONSE&&!reset;

    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;occupied<=0;free_bank<=BANK_BITS'(SLOTS);
            done<=0;failed<=0;active_bank<=0;active_slot<=0;word_index<=0;
            out_word<=0;out_tag<=0;new_tag<=0;write_word<=0;writing<=0;cancelled<=0;
            for(i=0;i<SLOTS;i=i+1)begin banks[i]<=BANK_BITS'(i);tags[i]<=0;end
        end else begin
            done<=0;failed<=0;
            // An in-flight word is always drained before cancellation returns.
            // Other phases can stop immediately because no memory response is pending.
            if(abort&&phase!=IDLE&&phase!=WAIT_RESPONSE)begin
                phase<=IDLE;done<=1;failed<=1;
            end else case(phase)
                IDLE:if(cmd_valid)begin
                    if(abort||{1'b0,cmd_slot}>=SLOTS||(!cmd_write&&!occupied[cmd_slot]))begin
                        done<=1;failed<=1;
                    end else begin
                        active_slot<=cmd_slot;word_index<=0;writing<=cmd_write;cancelled<=0;
                        if(cmd_write)begin active_bank<=free_bank;new_tag<=cmd_tag;phase<=WRITE_IN;end
                        else begin active_bank<=banks[cmd_slot];out_tag<=tags[cmd_slot];phase<=REQUEST;end
                    end
                end
                WRITE_IN:if(in_valid)begin write_word<=in_word;phase<=REQUEST;end
                REQUEST:if(mem_req_ready)phase<=WAIT_RESPONSE;
                WAIT_RESPONSE:begin
                    if(abort)cancelled<=1;
                    if(mem_rsp_valid)begin
                        if(mem_rsp_error||abort||cancelled)begin phase<=IDLE;done<=1;failed<=1;end
                        else if(writing)begin
                            if(word_index==WORDS-1)begin
                                // Atomically rotate the shared staging bank into the slot.
                                banks[active_slot]<=active_bank;
                                free_bank<=banks[active_slot];tags[active_slot]<=new_tag;
                                occupied[active_slot]<=1;phase<=IDLE;done<=1;
                            end else begin word_index<=word_index+1'b1;phase<=WRITE_IN;end
                        end else begin out_word<=mem_rdata;phase<=READ_OUT;end
                    end
                end
                READ_OUT:if(out_ready)begin
                    if(word_index==WORDS-1)begin phase<=IDLE;done<=1;end
                    else begin word_index<=word_index+1'b1;phase<=REQUEST;end
                end
                default:phase<=IDLE;
            endcase
        end
    end
endmodule
