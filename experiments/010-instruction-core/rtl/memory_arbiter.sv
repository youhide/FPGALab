// Two masters, one acknowledged memory transaction at a time.
// Master B is read-only (CPU loads); A handles intercepted writes and undo.
module memory_arbiter #(parameter ADDR_BITS=15)(
    input logic clk,reset,
    input logic a_valid,a_write,
    input logic[ADDR_BITS-1:0] a_addr,
    input logic[31:0] a_wdata,
    output wire a_ready,a_rsp_valid,a_error,
    input logic a_rsp_ready,
    output wire[31:0] a_rdata,
    input logic b_valid,
    input logic[11:0] b_addr,
    output wire b_ready,b_rsp_valid,b_error,
    input logic b_rsp_ready,
    output wire[31:0] b_rdata,
    output wire mem_valid,mem_write,
    output wire[ADDR_BITS-1:0] mem_addr,
    output wire[31:0] mem_wdata,
    input logic mem_ready,mem_rsp_valid,mem_error,
    output wire mem_rsp_ready,
    input logic[31:0] mem_rdata
);
    localparam[1:0] IDLE=0,ISSUE=1,RESPONSE=2;
    logic[1:0] phase;
    logic owner,prefer_b;
    assign a_ready=phase==ISSUE&&!owner&&mem_ready&&!reset;
    assign b_ready=phase==ISSUE&&owner&&mem_ready&&!reset;
    assign mem_valid=phase==ISSUE&&(owner?b_valid:a_valid)&&!reset;
    assign mem_write=!owner&&a_write;
    assign mem_addr=owner?ADDR_BITS'(b_addr):a_addr;
    assign mem_wdata=owner?32'd0:a_wdata;
    assign a_rsp_valid=phase==RESPONSE&&!owner&&mem_rsp_valid&&!reset;
    assign b_rsp_valid=phase==RESPONSE&&owner&&mem_rsp_valid&&!reset;
    assign a_error=mem_error;assign b_error=mem_error;
    assign a_rdata=mem_rdata;assign b_rdata=mem_rdata;
    assign mem_rsp_ready=phase==RESPONSE&&(owner?b_rsp_ready:a_rsp_ready)&&!reset;
    always @(posedge clk)begin
        if(reset)begin phase<=IDLE;owner<=0;prefer_b<=0;end
        else case(phase)
            IDLE:if(a_valid||b_valid)begin owner<=b_valid&&(!a_valid||prefer_b);phase<=ISSUE;end
            ISSUE:if(mem_valid&&mem_ready)begin prefer_b<=!owner;phase<=RESPONSE;end
            RESPONSE:if(mem_rsp_valid&&mem_rsp_ready)phase<=IDLE;
            default:phase<=IDLE;
        endcase
    end
endmodule
