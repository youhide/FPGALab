// Pipeline variant of the original word-addressed instruction core (010).
// Instruction ROM is deliberately tiny and fixed for this experiment.
module tiny_cpu(
    input logic clk,reset,req_valid,req_restore,
    input logic[3:0] req_inputs,
    input logic[255:0] req_regs,
    output wire req_ready,
    output logic rsp_valid,rsp_error,
    input logic rsp_ready,
    output logic[255:0] rsp_regs,
    output wire write_valid,
    input logic write_ready,write_done,write_error,
    output logic[11:0] write_address,
    output logic[31:0] write_data,
    output wire load_valid,
    input logic load_ready,load_rsp_valid,load_error,
    output wire load_rsp_ready,
    output wire[11:0] load_address,
    input logic[31:0] load_data
);
    localparam[3:0] IDLE=0,FETCH=1,DECODE=2,EXEC=3,COMMIT=4,WRITE_REQ=5,WRITE_WAIT=6,READ_REQ=7,READ_WAIT=8,RESPOND=9;
    logic[3:0] phase;
    logic[31:0] frame,pc,gpr[0:3],timer,flags;
    logic[3:0] input_mask;
    logic[1:0] read_dst;
    logic[11:0] address_latched;
    logic[5:0] budget;
    logic[15:0] instr, fetched;
    logic[31:0] operand_a,operand_b,alu_result;
    logic[1:0] alu_dst;
    wire[3:0] operation=fetched[15:12];
    wire[1:0] dst=fetched[11:10],src=fetched[9:8];
    wire[31:0] immediate={24'd0,fetched[7:0]};
    assign req_ready=phase==IDLE&&!reset;
    assign write_valid=phase==WRITE_REQ&&!reset;
    assign load_valid=phase==READ_REQ&&!reset;
    assign load_rsp_ready=phase==READ_WAIT&&!reset;
    assign load_address=address_latched;

    // Original, immutable test program: two routines yield at explicit frame boundaries.
    always @* begin
        case(pc)
             0:instr=16'h6800;  1:instr=16'h1c00;  2:instr=16'h3e00;
             3:instr=16'h3d00;  4:instr=16'h2c00;  5:instr=16'h4001;
             6:instr=16'h4403;  7:instr=16'h9000;  8:instr=16'h1c00;
             9:instr=16'h5d00; 10:instr=16'h2c00; 11:instr=16'h4001;
            12:instr=16'h4401; 13:instr=16'h6800; 14:instr=16'h7810;
            15:instr=16'h4407; 16:instr=16'h9000; 17:instr=16'h8000;
            default:instr=16'hf000;
        endcase
    end
    task automatic write_reg(input[1:0] index,input[31:0] value);
        begin gpr[index]<=value;flags<={31'd0,value==0};end
    endtask
    task automatic trap;
        begin rsp_regs<={flags,timer,gpr[3],gpr[2],gpr[1],gpr[0],pc,frame};
            rsp_error<=1;rsp_valid<=1;phase<=RESPOND;end
    endtask
    integer i;
    always @(posedge clk)begin
        if(reset)begin
            frame<=0;pc<=0;timer<=0;flags<=0;for(i=0;i<4;i=i+1)gpr[i]<=0;
            phase<=IDLE;rsp_valid<=0;rsp_error<=0;rsp_regs<=0;budget<=0;input_mask<=0;
            read_dst<=0;address_latched<=0;write_address<=0;write_data<=0;
            fetched<=0;operand_a<=0;operand_b<=0;alu_result<=0;alu_dst<=0;
        end else case(phase)
            IDLE:if(req_valid)begin
                rsp_error<=0;
                if(req_restore)begin
                    frame<=req_regs[31:0];pc<=req_regs[63:32];
                    for(i=0;i<4;i=i+1)gpr[i]<=req_regs[64+i*32+:32];
                    timer<=req_regs[223:192];flags<=req_regs[255:224];
                    rsp_regs<=req_regs;rsp_valid<=1;phase<=RESPOND;
                end else begin input_mask<=req_inputs;budget<=0;phase<=FETCH;end
            end
            FETCH:begin fetched<=instr;phase<=DECODE;end
            DECODE:begin operand_a<=gpr[dst];operand_b<=gpr[src];phase<=EXEC;end
            EXEC:begin
                if(budget==31)trap();
                else begin
                    pc<=pc+32'd1;timer<=timer+32'd1;budget<=budget+1'b1;phase<=FETCH;
                    case(operation)
                        1:begin address_latched<=12'(operand_b+immediate);read_dst<=dst;phase<=READ_REQ;end
                        2:begin write_address<=12'(operand_b+immediate);write_data<=operand_a;phase<=WRITE_REQ;end
                        3:begin alu_result<=operand_a+operand_b;alu_dst<=dst;phase<=COMMIT;end
                        4:begin alu_result<=operand_a+immediate;alu_dst<=dst;phase<=COMMIT;end
                        5:begin alu_result<=operand_a^operand_b;alu_dst<=dst;phase<=COMMIT;end
                        6:begin alu_result<={28'd0,input_mask};alu_dst<=dst;phase<=COMMIT;end
                        7:if(operand_a!=0)pc<=immediate;
                        8:pc<=immediate;
                        9:begin
                            frame<=frame+32'd1;
                            rsp_regs<={flags,timer+32'd1,gpr[3],gpr[2],gpr[1],gpr[0],pc+32'd1,frame+32'd1};
                            rsp_valid<=1;phase<=RESPOND;
                        end
                        default:trap();
                    endcase
                end
            end
            COMMIT:begin write_reg(alu_dst,alu_result);phase<=FETCH;end
            WRITE_REQ:if(write_ready)phase<=WRITE_WAIT;
            WRITE_WAIT:if(write_done)begin if(write_error)trap();else phase<=FETCH;end
            READ_REQ:if(load_ready)phase<=READ_WAIT;
            READ_WAIT:if(load_rsp_valid)begin if(load_error)trap();else begin write_reg(read_dst,load_data);phase<=FETCH;end end
            RESPOND:if(rsp_ready)begin rsp_valid<=0;phase<=IDLE;end
            default:trap();
        endcase
    end
endmodule
