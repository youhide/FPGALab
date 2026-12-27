// Original framed 16-bit core extension protocol for the public MiSTer
// hps_io EXT_BUS interface. No direct access to the board's GP primitive.
// Command words chosen outside the pinned framework's documented command cases.
module ext_gp_bridge(input wire clk,reset,
    input wire io_enable,fp_enable,io_strobe,input wire[15:0] io_din,
    output wire claim,output reg[15:0] io_dout,
    output reg[31:0] gp_out,input wire[31:0] gp_in);
    localparam [15:0] CMD_ID=16'hf6a0,CMD_WRITE=16'hf6a1,CMD_READ=16'hf6a2;
    localparam [2:0] FIRST=0,OTHER=1,ID=2,WRITE_LO=3,WRITE_HI=4,READ_LO=5,READ_HI=6,DONE=7;
    reg[2:0] phase;
    reg owned,commit_pending,armed;
    reg[3:0] startup;
    reg[15:0] lo;
    reg[31:0] snapshot;
    reg next_toggle;
    // Never intercept file-transfer or ordinary framework commands.
    assign claim=io_enable&&!fp_enable&&owned&&armed&&!reset;
    always @(posedge clk)begin
        if(reset)begin
            phase<=FIRST;owned<=0;armed<=0;startup<=0;io_dout<=0;gp_out<=0;commit_pending<=0;next_toggle<=0;lo<=0;snapshot<=0;
        end else begin
            // Reset invalidates the entire previously active host frame.
            // Wait eight clean clock edges (the downstream GP transport
            // primes first), then require an observed bus-idle boundary.
            if(!armed)begin
                phase<=FIRST;owned<=0;io_dout<=0;
                if(startup!=8)startup<=startup+1'b1;
                else if(!io_enable&&!fp_enable)armed<=1;
            end else begin
            if(commit_pending)begin gp_out[31]<=next_toggle;commit_pending<=0;end
            if(!io_enable)begin phase<=FIRST;owned<=0;io_dout<=0;end
            else if(fp_enable)begin phase<=OTHER;owned<=0;io_dout<=0;end
            else if(io_strobe)case(phase)
                FIRST:begin
                    case(io_din)
                        CMD_ID:begin owned<=1;phase<=ID;io_dout<=16'h464c;end
                        CMD_WRITE:begin owned<=1;phase<=WRITE_LO;io_dout<=0;end
                        CMD_READ:begin owned<=1;phase<=READ_LO;snapshot<=gp_in;io_dout<=0;end
                        default:begin owned<=0;phase<=OTHER;io_dout<=0;end
                    endcase
                end
                ID:begin io_dout<=16'h0001;phase<=DONE;end
                WRITE_LO:begin lo<=io_din;io_dout<=0;phase<=WRITE_HI;end
                WRITE_HI:begin
                    // Identical publication is an idempotent transport retry.
                    if({io_din,lo}==gp_out&&!commit_pending)io_dout<=0;
                    else if(commit_pending||gp_out[31]!=gp_in[31]||io_din[15]==gp_out[31])io_dout<=16'he001;
                    else begin
                        // Set the bundled data before toggling request on the subsequent edge.
                        gp_out[30:0]<={io_din[14:0],lo};next_toggle<=io_din[15];commit_pending<=1;io_dout<=0;
                    end
                    phase<=DONE;
                end
                READ_LO:begin io_dout<=snapshot[15:0];phase<=READ_HI;end
                READ_HI:begin io_dout<=snapshot[31:16];phase<=DONE;end
                DONE:io_dout<=16'he002;
                default:begin end
            endcase
            end
        end
    end
endmodule
