// Synchronous, one-request-at-a-time RAM adapter. Only the live bank is initialized.
// The page-undo engine owns the validity of the remaining four history banks.
// No whole-array reset, simulation-only fault injection or asynchronous RAM read.
module console_ram #(
    parameter integer WORDS=4096,BANKS=5,
    parameter integer DEPTH=WORDS*BANKS,
    parameter integer ADDR_BITS=$clog2(DEPTH)
)(
    input logic clk,reset,
    output logic boot_ready,
    input logic req_valid,req_write,
    input logic[ADDR_BITS-1:0] addr,
    input logic[31:0] wdata,
    output wire req_ready,
    output logic rsp_valid,rsp_error,
    output logic[31:0] rdata,
    input logic rsp_ready
);
    logic[31:0] ram[0:DEPTH-1];
    logic[ADDR_BITS-1:0] init_addr;
    logic[31:0] init_word;
    wire accept=req_valid&&req_ready;
    wire in_range=32'(addr)<DEPTH;
    wire initializing=!reset&&!boot_ready;
    wire write_enable=initializing||(accept&&in_range&&req_write);
    wire read_enable=accept&&in_range&&!req_write;
    wire[ADDR_BITS-1:0] write_addr=initializing?init_addr:addr;
    wire[31:0] write_word=initializing?init_word:wdata;
    assign req_ready=boot_ready&&!rsp_valid&&!reset;

    always @(posedge clk)begin
        if(write_enable)ram[write_addr]<=write_word;
        if(read_enable)rdata<=ram[addr];
    end
    always @(posedge clk)begin
        if(reset)begin
            boot_ready<=0;init_addr<=0;init_word<=0;
            rsp_valid<=0;rsp_error<=0;
        end else if(!boot_ready)begin
            if(init_addr==ADDR_BITS'(WORDS-1))boot_ready<=1;
            else begin init_addr<=init_addr+1'b1;init_word<=init_word+32'h9e3779b9;end
        end else if(accept)begin
            rsp_valid<=1;rsp_error<=!in_range;
        end else if(rsp_valid&&rsp_ready)begin
            rsp_valid<=0;rsp_error<=0;
        end
    end
endmodule
