// Transaction-level bundled-data echo over a 32-bit asynchronous GP port.
// The host establishes payload before toggling request, and holds it until ACK.
// No HPS address, host driver, or board-specific MMIO behavior is assumed.
module gp_echo(input wire clk, reset,input wire [31:0] gp_out,
               output wire [31:0] gp_in);
    (* async_reg="true" *) reg req_meta,req_sync;
    reg settle,ack,primed;
    reg [30:0] payload,reply;
    reg [2:0] warmup;
    assign gp_in={ack,reply};
    always @(posedge clk) begin
        if(reset)begin req_meta<=0;req_sync<=0;settle<=0;ack<=0;primed<=0;
            warmup<=0;payload<=0;reply<=0;
        end else begin
            req_meta<=gp_out[31];req_sync<=req_meta;
            // After reset, establish the baseline request phase without executing
            // an old transaction. The host must re-establish its session.
            if(!primed)begin
                if(warmup==4)begin ack<=req_sync;primed<=1;end
                else warmup<=warmup+1;
            end else if(!settle && req_sync!=ack)begin
                payload<=gp_out[30:0];settle<=1;
            end else if(settle)begin
                // One additional edge after toggle synchronization before publish.
                reply<=payload ^ 31'h35a1c6d2;ack<=req_sync;settle<=0;
            end
        end
    end
endmodule
