// Original bundled-data GP transport for the board-neutral 32-bit mailbox.
// One toggle per segment. The host holds payload stable through acknowledgement.
// Transport resets discard a partial write and cached read; the mailbox's own
// sequence protocol remains responsible for command-level uncertain completion.
module gp_mailbox(input wire clk,reset,input wire [31:0] gp_out,
    output wire [31:0] gp_in,
    output wire bus_valid,bus_write,output reg [5:0] bus_addr,output reg [31:0] bus_wdata,
    input wire bus_ready,bus_rsp_valid,bus_rsp_error,input wire [31:0] bus_rdata,
    output wire bus_rsp_ready);
    localparam [2:0] IDLE=0,CAPTURE=1,DECODE=2,SEND=3,WAIT_RSP=4;
    localparam [2:0] READ=0,WRITE_LO=1,WRITE_HI=2,READ_HI=3,ABORT=4;
    localparam [2:0] OK=0,BUS_ERROR=1,MALFORMED=2,STATE_ERROR=3;
    reg [2:0] phase,warmup,status;
    (* async_reg="true" *) reg req_meta,req_sync;
    reg primed,ack,request,write_staged,read_cached,writing;
    reg [30:0] packet;
    reg [15:0] reply_data,read_high;
    wire [2:0] kind=packet[30:28];
    assign gp_in={ack,status,12'b0,reply_data};
    assign bus_valid=phase==SEND&&!reset;
    assign bus_write=writing;
    assign bus_rsp_ready=phase==WAIT_RSP&&!reset;
    task automatic reply(input [2:0] code,input [15:0] data);
        begin status<=code;reply_data<=data;ack<=request;phase<=IDLE;end
    endtask
    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;warmup<=0;status<=0;ack<=0;req_meta<=0;req_sync<=0;primed<=0;
            request<=0;write_staged<=0;read_cached<=0;writing<=0;packet<=0;
            reply_data<=0;read_high<=0;bus_addr<=0;bus_wdata<=0;
        end else begin
            req_meta<=gp_out[31];req_sync<=req_meta;
            if(!primed)begin
                if(warmup==4)begin ack<=req_sync;primed<=1;end
                else warmup<=warmup+1;
            end else case(phase)
                IDLE:if(req_sync!=ack)begin request<=req_sync;phase<=CAPTURE;end
                CAPTURE:begin packet<=gp_out[30:0];phase<=DECODE;end
                DECODE:case(kind)
                    READ:begin
                        if(packet[27:6]!=0)reply(MALFORMED,0);
                        else if(write_staged)reply(STATE_ERROR,0);
                        else begin bus_addr<=packet[5:0];writing<=0;read_cached<=0;phase<=SEND;end
                    end
                    WRITE_LO:begin
                        if(packet[27:22]!=0)reply(MALFORMED,0);
                        else if(write_staged)reply(STATE_ERROR,0);
                        else begin bus_addr<=packet[21:16];bus_wdata[15:0]<=packet[15:0];
                            write_staged<=1;read_cached<=0;reply(OK,0);end
                    end
                    WRITE_HI:begin
                        if(packet[27:16]!=0)reply(MALFORMED,0);
                        else if(!write_staged)reply(STATE_ERROR,0);
                        else begin bus_wdata[31:16]<=packet[15:0];writing<=1;write_staged<=0;phase<=SEND;end
                    end
                    READ_HI:begin
                        if(packet[27:0]!=0)reply(MALFORMED,0);
                        else if(!read_cached||write_staged)reply(STATE_ERROR,0);
                        else reply(OK,read_high);
                    end
                    ABORT:begin
                        if(packet[27:0]!=0)reply(MALFORMED,0);
                        else begin write_staged<=0;read_cached<=0;reply(OK,0);end
                    end
                    default:reply(MALFORMED,0);
                endcase
                SEND:if(bus_ready)phase<=WAIT_RSP;
                WAIT_RSP:if(bus_rsp_valid)begin
                    if(bus_rsp_error)begin read_cached<=0;reply(BUS_ERROR,0);end
                    else if(writing)reply(OK,0);
                    else begin read_high<=bus_rdata[31:16];read_cached<=1;reply(OK,bus_rdata[15:0]);end
                end
                default:phase<=IDLE;
            endcase
        end
    end
endmodule
