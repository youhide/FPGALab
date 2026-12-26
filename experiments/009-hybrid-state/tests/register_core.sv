// Toy core with stateful registers and two intercepted memory writes per tick.
// Low 32 bits hold frame; upper words are accumulator, RNG and flags.
module register_core(
    input logic clk,reset,req_valid,req_restore,
    input logic[3:0] req_inputs,
    input logic[127:0] req_regs,
    output wire req_ready,
    output logic rsp_valid,rsp_error,
    input logic rsp_ready,
    output logic[127:0] rsp_regs,
    output wire write_valid,
    input logic write_ready,write_done,write_error,
    output wire[11:0] write_address,
    output wire[31:0] write_data
);
    localparam[127:0] INITIAL={32'h10203040,32'h12345678,32'h00000001,32'd0};
    localparam[2:0] IDLE=0,WRITE_A=1,WAIT_A=2,WRITE_B=3,WAIT_B=4,RESPOND=5;
    logic[2:0] phase;
    logic[127:0] state,planned;
    wire[31:0] frame=state[31:0],acc=state[63:32],rng=state[95:64],flags=state[127:96];
    wire[31:0] next_rng={rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
    wire[31:0] next_acc=acc+next_rng+{28'd0,req_inputs};
    wire[31:0] next_flags={flags[30:0],flags[31]}^{28'd0,req_inputs};
    assign req_ready=phase==IDLE&&!reset;
    assign write_valid=(phase==WRITE_A||phase==WRITE_B)&&!reset;
    assign write_address={frame[6:0],phase==WRITE_A?5'd0:5'd5};
    assign write_data=phase==WRITE_A?(planned[63:32]^planned[95:64]):(planned[127:96]^frame);
    always @(posedge clk)begin
        if(reset)begin phase<=IDLE;state<=INITIAL;planned<=0;rsp_valid<=0;rsp_regs<=INITIAL;rsp_error<=0;end
        else case(phase)
            IDLE:if(req_valid)begin
                rsp_error<=0;
                if(req_restore)begin state<=req_regs;rsp_regs<=req_regs;rsp_valid<=1;phase<=RESPOND;end
                else begin planned<={next_flags,next_rng,next_acc,frame+32'd1};phase<=WRITE_A;end
            end
            WRITE_A:if(write_ready)phase<=WAIT_A;
            WAIT_A:if(write_done)begin
                if(write_error)begin rsp_error<=1;rsp_regs<=state;rsp_valid<=1;phase<=RESPOND;end
                else phase<=WRITE_B;
            end
            WRITE_B:if(write_ready)phase<=WAIT_B;
            WAIT_B:if(write_done)begin
                rsp_error<=write_error;rsp_valid<=1;phase<=RESPOND;
                if(!write_error)begin state<=planned;rsp_regs<=planned;end else rsp_regs<=state;
            end
            RESPOND:if(rsp_ready)begin rsp_valid<=0;phase<=IDLE;end
            default:phase<=IDLE;
        endcase
    end
endmodule
