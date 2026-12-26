// Simulation adapter: deliberate request backpressure, variable service
// cycles, persistent response, optional bad response for fault-injection.
// The attached Rally's algorithm has not changed.
module delayed_rally(
    input logic clk,reset,
    input logic req_valid,
    output wire req_ready,
    input logic req_restore,
    input logic [3:0] req_inputs,
    input logic [127:0] req_checkpoint,
    output logic rsp_valid,
    input logic rsp_ready,
    output logic [127:0] rsp_checkpoint,
    input logic [1:0] corrupt_response
);
    localparam [2:0] IDLE=0,DELAY=1,EXECUTE=2,CAPTURE=3,RESPOND=4;
    logic [2:0] phase;
    logic [3:0] delay;
    logic [15:0] prng;
    logic saved_restore;
    logic [3:0] saved_inputs;
    logic [127:0] saved_checkpoint;
    wire [127:0] state;
    assign req_ready=(phase==IDLE)&&prng[0]&&!reset;
    rally core(.clk(clk),.reset(reset),.step(phase==EXECUTE&&!saved_restore),
        .restore(phase==EXECUTE&&saved_restore),.p1(saved_inputs[1:0]),.p2(saved_inputs[3:2]),
        .checkpoint(saved_checkpoint),.state(state));
    always @(posedge clk) begin
        if(reset) begin
            phase<=IDLE;prng<=16'hace1;delay<=0;rsp_valid<=0;rsp_checkpoint<=0;
            saved_restore<=0;saved_inputs<=0;saved_checkpoint<=0;
        end else begin
            prng<={prng[14:0],prng[15]^prng[13]^prng[12]^prng[10]};
            case(phase)
                IDLE: if(req_valid&&req_ready) begin
                    saved_restore<=req_restore;saved_inputs<=req_inputs;saved_checkpoint<=req_checkpoint;
                    delay<={1'b0,prng[3:1]}+1;phase<=DELAY;
                end
                DELAY: if(delay==1) phase<=EXECUTE;else delay<=delay-1;
                EXECUTE: phase<=CAPTURE;
                CAPTURE: begin
                    rsp_checkpoint<=(corrupt_response==1) ? state^128'd1 :
                        (corrupt_response==2) ? state^(128'd1<<72) : state;
                    rsp_valid<=1;phase<=RESPOND;
                end
                RESPOND: if(rsp_ready) begin rsp_valid<=0;phase<=IDLE;end
                default: phase<=IDLE;
            endcase
        end
    end
endmodule
