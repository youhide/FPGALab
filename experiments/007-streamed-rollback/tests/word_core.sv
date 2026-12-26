// Simulation core whose complete state is a real 16 KiB word array. A restore
// is streamed into an inactive bank and made active only by COMMIT_IMPORT.
module word_core #(parameter integer WORDS=4096,parameter INDEX_BITS=$clog2(WORDS))(
    input logic clk,reset,
    input logic req_valid,
    output wire req_ready,
    input logic [1:0] req_op,
    input logic [3:0] req_inputs,
    output logic rsp_valid,rsp_error,
    input logic rsp_ready,
    output logic [31:0] rsp_frame,
    output wire export_valid,
    output wire [31:0] export_word,
    input logic export_ready,
    input logic import_valid,
    input logic [31:0] import_word,
    output wire import_ready
);
    localparam [1:0] IDLE=0,EXPORT=1,IMPORT=2,RESPOND=3;
    logic[1:0] phase;
    logic active,staged;
    logic[31:0] ram[0:2*WORDS-1];
    logic[INDEX_BITS-1:0] idx;
    wire[31:0] frame=ram[active*WORDS];
    wire[31:0] address_a=1+frame%(WORDS-1),address_b=1+(frame+17)%(WORDS-1);
    integer i;
    assign req_ready=phase==IDLE&&!reset;
    assign export_valid=phase==EXPORT&&!reset;
    assign export_word=ram[active*WORDS+idx];
    assign import_ready=phase==IMPORT&&!reset;
    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;active<=0;staged<=0;idx<=0;rsp_valid<=0;rsp_error<=0;rsp_frame<=0;
            for(i=0;i<WORDS;i=i+1)begin
                ram[i]<=i==0?0:32'(i)*32'h9e3779b9;
                ram[WORDS+i]<=0;
            end
        end else case(phase)
            IDLE:if(req_valid)begin
                rsp_error<=0;idx<=0;
                case(req_op)
                    0:begin
                        ram[active*WORDS+address_a]<=ram[active*WORDS+address_a]^{28'd0,req_inputs}^{frame+32'd1};
                        ram[active*WORDS+address_b]<=ram[active*WORDS+address_b]+{28'd0,req_inputs}+frame;
                        ram[active*WORDS]<=frame+1;staged<=0;
                        rsp_frame<=frame+1;rsp_valid<=1;phase<=RESPOND;
                    end
                    1:phase<=EXPORT;
                    2:begin staged<=0;phase<=IMPORT;end
                    3:begin
                        if(!staged)begin rsp_error<=1;rsp_frame<=frame;end
                        else begin active<=!active;staged<=0;rsp_frame<=ram[(!active)*WORDS];end
                        rsp_valid<=1;phase<=RESPOND;
                    end
                endcase
            end
            EXPORT:if(export_ready)begin
                if(idx==WORDS-1)begin rsp_frame<=frame;rsp_valid<=1;phase<=RESPOND;end
                else idx<=idx+1'b1;
            end
            IMPORT:if(import_valid)begin
                ram[(!active)*WORDS+idx]<=import_word;
                if(idx==WORDS-1)begin staged<=1;rsp_frame<=ram[(!active)*WORDS];rsp_valid<=1;phase<=RESPOND;end
                else idx<=idx+1'b1;
            end
            RESPOND:if(rsp_ready)begin rsp_valid<=0;phase<=IDLE;end
        endcase
    end
endmodule
