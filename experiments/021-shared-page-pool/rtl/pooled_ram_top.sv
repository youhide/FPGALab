// Synthesizable pool + synchronous word RAM. The nominal history capacity is
// 32 pages across four frames, rather than four complete 16 KiB banks.
module pooled_ram_top(
    input logic clk,reset,valid,
    input logic[2:0] op,
    input logic[11:0] write_address,
    input logic[31:0] write_data,target_frame,
    output wire boot_ready,ready,done,rejected,pool_full,fault,frame_open,
    output wire[31:0] published_frame,retained_floor,
    output wire[5:0] allocated_pages,
    // Read-only guest port. The coordinator must quiesce the guest during
    // rewind/release, as in the original integrated console.
    input logic load_valid,
    input logic[11:0] load_address,
    output wire load_ready,load_rsp_valid,load_error,
    input logic load_rsp_ready,
    output wire[31:0] load_data
);
    wire core_reset=reset||!boot_ready;
    wire req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
    wire[12:0] addr;
    wire[31:0] wdata,rdata;
    wire a_valid,a_write,a_ready,a_rsp_valid,a_error,a_rsp_ready;
    wire[12:0] a_addr;
    wire[31:0] a_wdata,a_rdata;
    pooled_undo pool(clk,core_reset,valid,op,write_address,write_data,target_frame,ready,done,rejected,pool_full,fault,
        frame_open,published_frame,retained_floor,allocated_pages,a_valid,a_write,a_addr,a_wdata,a_ready,a_rsp_valid,a_error,a_rdata,a_rsp_ready);
    memory_arbiter #(.ADDR_BITS(13)) arb(clk,core_reset,a_valid,a_write,a_addr,a_wdata,
        a_ready,a_rsp_valid,a_error,a_rsp_ready,a_rdata,load_valid,load_address,load_ready,
        load_rsp_valid,load_error,load_rsp_ready,load_data,req_valid,req_write,addr,wdata,
        req_ready,rsp_valid,rsp_error,rsp_ready,rdata);
    console_ram #(.DEPTH(5120),.ADDR_BITS(13)) mem(clk,reset,boot_ready,
        req_valid,req_write,addr,wdata,req_ready,rsp_valid,rsp_error,rdata,rsp_ready);
endmodule
