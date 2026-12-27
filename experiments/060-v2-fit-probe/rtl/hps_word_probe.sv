// Offline-only bundled-word stimulus bridge for the raw HPS GP primitive.
// This is NOT Main_MiSTer, its UIO protocol, or an electrical signoff.
module hps_word_probe(input wire clk,reset,input wire[31:0] raw_request,
    output wire[31:0] raw_reply,output reg io_enable,fp_enable,io_strobe,
    output reg[15:0] io_din,input wire claim,input wire[15:0] io_dout);
    localparam [2:0] IDLE=0,CAPTURE=1,STROBE=2,SETTLE=3,REPLY=4,ACK=5;
    (* async_reg="true" *) reg meta,sync;
    reg[2:0] warmup,phase;
    reg primed,ack,target,reply_claim;
    reg[15:0] reply_data;
    assign raw_reply={ack,14'd0,reply_claim,reply_data};
    always @(posedge clk)begin
        if(reset)begin
            meta<=0;sync<=0;warmup<=0;phase<=IDLE;primed<=0;ack<=0;target<=0;
            io_enable<=0;fp_enable<=0;io_strobe<=0;io_din<=0;reply_claim<=0;reply_data<=0;
        end else begin
            meta<=raw_request[31];sync<=meta;
            if(!primed)begin
                if(warmup==4)begin ack<=sync;primed<=1;end else warmup<=warmup+1'b1;
            end else case(phase)
                IDLE:if(sync!=ack)begin target<=sync;phase<=CAPTURE;end
                CAPTURE:begin io_enable<=raw_request[30];fp_enable<=raw_request[29];io_din<=raw_request[15:0];phase<=STROBE;end
                STROBE:begin io_strobe<=io_enable;phase<=SETTLE;end
                SETTLE:begin io_strobe<=0;phase<=REPLY;end
                // Publish bundled response one full edge before ACK.
                REPLY:begin reply_claim<=claim;reply_data<=io_dout;phase<=ACK;end
                ACK:begin ack<=target;phase<=IDLE;end
                default:phase<=IDLE;
            endcase
        end
    end
endmodule
