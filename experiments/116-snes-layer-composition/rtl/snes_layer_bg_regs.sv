// Conservative mode-0 BG1 register subset; unsupported layer/mode/color
// features are refused rather than silently treated as functional.
module snes_layer_bg_regs(
    input logic clk,reset,valid,write,
    input logic [23:0] address,
    input logic [7:0] wdata,
    output logic selected,ready,rejected,
    output logic [14:0] map_base,tile_base,
    output logic [9:0] scroll_x,scroll_y,
    output logic enabled,obj_enabled,mode1,
    input logic restore_valid,
    input logic [52:0] restore_state,
    output logic restore_accepted,
    output logic [52:0] checkpoint
);
    logic [5:0] map_page;
    logic [3:0] tile_page;
    logic [15:0] raw_x,raw_y;
    logic [7:0] prev_scroll;
    wire [15:0] regaddr=address[15:0];
    assign map_base={map_page[4:0],10'b0};
    assign tile_base={tile_page[2:0],12'b0};
    assign scroll_x=raw_x[9:0];assign scroll_y=raw_y[9:0];
    assign checkpoint={mode1,obj_enabled,map_page,tile_page,raw_x,raw_y,prev_scroll,enabled};
    assign restore_accepted=restore_valid&&!valid&&!reset;
    always_comb begin
        selected=0;ready=0;rejected=0;
        if(!address[22])case(regaddr)
            16'h2105,16'h2107,16'h210b,16'h210d,16'h210e,16'h212c,16'h212d,16'h2130,16'h2131,16'h2133:selected=1;
            default:;
        endcase
        if(valid&&selected&&!reset)begin
            if(!write)rejected=1;
            else case(regaddr)
                16'h2105:ready=wdata==0||wdata==1;
                16'h212d,16'h2130,16'h2131,16'h2133:ready=wdata==0;
                16'h2107:ready=wdata[1:0]==0;
                16'h210b:ready=wdata[7:4]==0;
                16'h212c:ready=(wdata&8'hee)==0;
                16'h210d,16'h210e:ready=1;
                default:ready=0;
            endcase
            if(write&&!ready)rejected=1;
        end
    end
    always_ff @(posedge clk)begin
        if(reset)begin map_page<=0;tile_page<=0;raw_x<=0;raw_y<=0;prev_scroll<=0;enabled<=0;obj_enabled<=0;mode1<=0;end
        else if(restore_accepted){mode1,obj_enabled,map_page,tile_page,raw_x,raw_y,prev_scroll,enabled}<=restore_state;
        else if(valid&&selected&&ready)case(regaddr)
            16'h2105:mode1<=wdata[0];
            16'h2107:map_page<=wdata[7:2];
            16'h210b:tile_page<=wdata[3:0];
            // Retain full internal horizontal high bits and shared previous
            // write latch, then expose the 10-bit scroll coordinate.
            16'h210d:begin raw_x<={wdata,prev_scroll[7:3],raw_x[10:8]};prev_scroll<=wdata;end
            16'h210e:begin raw_y<={wdata,prev_scroll};prev_scroll<=wdata;end
            16'h212c:begin enabled<=wdata[0];obj_enabled<=wdata[4];end
            default:;
        endcase
    end
endmodule
