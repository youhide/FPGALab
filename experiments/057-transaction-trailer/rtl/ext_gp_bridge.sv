// Version 2: explicit command markers and a required end-of-frame trailer.
// A reset or truncated write before the trailer must not publish a GP request.
module ext_gp_bridge(input wire clk,reset,
    input wire io_enable,fp_enable,io_strobe,input wire[15:0] io_din,
    output wire claim,output reg[15:0] io_dout,
    output reg[31:0] gp_out,input wire[31:0] gp_in);
    localparam [15:0] CMD_ID=16'hf6a0,CMD_WRITE=16'hf6a1,CMD_READ=16'hf6a2,
        WRITE_MARK=16'h4c57,READ_MARK=16'h4c52,TRAILER=16'h5aa5,COMPLETE=16'h434d;
    localparam [3:0] FIRST=0,OTHER=1,ID=2,WRITE_LO=3,WRITE_HI=4,WRITE_END=5,
        READ_LO=6,READ_HI=7,READ_END=8,DONE=9;
    reg[3:0] phase,startup;
    reg owned,armed,commit_pending,next_toggle;
    reg[31:0] staging,snapshot;
    assign claim=io_enable&&!fp_enable&&owned&&armed&&!reset;
    always @(posedge clk)begin
        if(reset)begin
            phase<=FIRST;startup<=0;armed<=0;owned<=0;io_dout<=0;
            gp_out<=0;commit_pending<=0;next_toggle<=0;staging<=0;snapshot<=0;
        end else if(!armed)begin
            phase<=FIRST;owned<=0;io_dout<=0;
            if(startup!=8)startup<=startup+1'b1;
            else if(!io_enable&&!fp_enable)armed<=1;
        end else begin
            if(commit_pending)begin gp_out[31]<=next_toggle;commit_pending<=0;end
            if(!io_enable)begin phase<=FIRST;owned<=0;io_dout<=0;end
            else if(fp_enable)begin phase<=OTHER;owned<=0;io_dout<=0;end
            else if(io_strobe)case(phase)
                FIRST:case(io_din)
                    CMD_ID:begin owned<=1;phase<=ID;io_dout<=16'h464c;end
                    CMD_WRITE:begin owned<=1;phase<=WRITE_LO;io_dout<=WRITE_MARK;end
                    CMD_READ:begin owned<=1;phase<=READ_LO;snapshot<=gp_in;io_dout<=READ_MARK;end
                    default:begin owned<=0;phase<=OTHER;io_dout<=0;end
                endcase
                ID:begin io_dout<=16'h0002;phase<=DONE;end
                WRITE_LO:begin staging[15:0]<=io_din;io_dout<=0;phase<=WRITE_HI;end
                WRITE_HI:begin staging[31:16]<=io_din;io_dout<=0;phase<=WRITE_END;end
                WRITE_END:begin
                    if(io_din!=TRAILER)io_dout<=16'he002;
                    else if(staging==gp_out&&!commit_pending)io_dout<=COMPLETE;
                    else if(commit_pending||gp_out[31]!=gp_in[31]||staging[31]==gp_out[31])io_dout<=16'he001;
                    else begin
                        gp_out[30:0]<=staging[30:0];next_toggle<=staging[31];
                        commit_pending<=1;io_dout<=COMPLETE;
                    end
                    phase<=DONE;
                end
                READ_LO:begin io_dout<=snapshot[15:0];phase<=READ_HI;end
                READ_HI:begin io_dout<=snapshot[31:16];phase<=READ_END;end
                READ_END:begin io_dout<=io_din==TRAILER?COMPLETE:16'he002;phase<=DONE;end
                DONE:io_dout<=16'he002;
                default:begin end
            endcase
        end
    end
endmodule
