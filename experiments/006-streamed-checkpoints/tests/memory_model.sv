// Simulation-only RAM with request stalls, variable acknowledgment latency,
// and optional injected error at word 137. No physical memory controller.
module memory_model #(parameter WORDS=4096,parameter BANKS=5,parameter ADDR_BITS=$clog2(WORDS*BANKS))(
    input logic clk,reset,
    input logic req_valid,req_write,
    input logic [ADDR_BITS-1:0] addr,
    input logic [31:0] wdata,
    output wire req_ready,
    output logic rsp_valid,rsp_error,
    output logic [31:0] rdata,
    input logic rsp_ready,
    input logic inject_error,
    input logic [31:0] error_index
);
    logic[31:0] ram[0:WORDS*BANKS-1];
    logic busy,write_latched;
    logic[ADDR_BITS-1:0] address_latched;
    logic[31:0] data_latched;
    logic[2:0] delay;
    logic[15:0] prng;
    assign req_ready=!busy&&!rsp_valid&&prng[0]&&!reset;
    always @(posedge clk)begin
        if(reset)begin
            busy<=0;rsp_valid<=0;rsp_error<=0;rdata<=0;delay<=0;
            address_latched<=0;data_latched<=0;write_latched<=0;prng<=16'hace1;
        end else begin
            prng<={prng[14:0],prng[15]^prng[13]^prng[12]^prng[10]};
            if(req_valid&&req_ready)begin
                if(addr>=WORDS*BANKS)$fatal(1,"out-of-range memory request");
                busy<=1;write_latched<=req_write;address_latched<=addr;data_latched<=wdata;
                delay<={1'b0,prng[2:1]}+1;
            end else if(busy)begin
                if(delay==1)begin
                    busy<=0;rsp_valid<=1;
                    rsp_error<=inject_error&&(address_latched%WORDS==error_index);
                    if(!(inject_error&&(address_latched%WORDS==error_index)))begin
                        if(write_latched)ram[address_latched]<=data_latched;
                        else rdata<=ram[address_latched];
                    end
                end else delay<=delay-1;
            end else if(rsp_valid&&rsp_ready)rsp_valid<=0;
        end
    end
endmodule
