// Offline routing probe; ordinary LED observation, not physical video or audio.
module console_probe(input wire clock,reset_n,input wire[3:0] select,output reg[7:0] led);
    wire passed,failed;
    wire[5:0] command_index;
    wire[15:0] sample_count,pixel_count;
    wire[31:0] audio_digest,raster_digest;
    wire[3:0] failure_code;
    console_selftest test(clock,!reset_n,passed,failed,command_index,sample_count,pixel_count,audio_digest,raster_digest,failure_code);
    always @* begin
        case(select)
            0:led={passed,failed,2'b0,failure_code};
            1:led={2'b0,command_index};
            2:led=sample_count[7:0];
            3:led=sample_count[15:8];
            4:led=pixel_count[7:0];
            5:led=pixel_count[15:8];
            6:led=audio_digest[7:0];
            7:led=audio_digest[15:8];
            8:led=audio_digest[23:16];
            9:led=audio_digest[31:24];
            10:led=raster_digest[7:0];
            11:led=raster_digest[15:8];
            12:led=raster_digest[23:16];
            13:led=raster_digest[31:24];
            default:led=0;
        endcase
    end
endmodule
