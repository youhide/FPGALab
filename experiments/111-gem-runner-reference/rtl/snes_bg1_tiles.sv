// Confirmed 16x16-tile crop from a standard 32-word tilemap row.
// Cache all 32 BG1 mode-0 palette entries, then read each map word
// once per tile and each planar row once. Complete atomic image swap.
module snes_bg1_tiles(
    input logic clk,reset,start,source_idle,
    input logic [31:0] source_frame,confirmed_floor,
    input logic force_blank,bg_enabled,
    input logic [14:0] map_base,tile_base,
    input logic [9:0] scroll_x,scroll_y,
    output logic ready,done,rejected,publish,read_valid,
    output logic [15:0] read_address,
    input logic read_ready,read_done,read_rejected,
    input logic [31:0] read_data,
    output logic front_valid,
    output logic [31:0] front_frame,
    input logic [13:0] front_index,
    output logic [14:0] front_rgb
);
    localparam IDLE=0,PAL_REQ=1,PAL_WAIT=2,MAP_REQ=3,MAP_WAIT=4,TILE_REQ=5,TILE_WAIT=6,PIXEL=7;
    logic [2:0] phase;
    logic [3:0] pal_word;
    logic [7:0] tile_index;
    logic [2:0] row,pixel;
    logic [15:0] entry,planes;
    logic [14:0] palette[0:31],image0[0:16383],image1[0:16383];
    logic bank,blank,layer_enabled;
    logic [14:0] held_map,held_tile;
    logic [4:0] held_col,held_row;
    wire [9:0] visible_y=scroll_y+10'd1;
    logic [31:0] held_frame;
    wire [4:0] tx=held_col+{1'b0,tile_index[3:0]},ty=held_row+{1'b0,tile_index[7:4]};
    wire [14:0] map_addr=held_map+{5'b0,ty,tx};
    wire [2:0] source_y=entry[15]?3'd7-row:row;
    wire [2:0] source_x=entry[14]?3'd7-pixel:pixel;
    wire [2:0] bit_index=3'd7-source_x;
    wire [14:0] tile_addr=held_tile+{2'b0,entry[9:0],3'b0}+{12'b0,source_y};
    wire [1:0] color_index={planes[{1'b1,bit_index}],planes[{1'b0,bit_index}]};
    wire [4:0] palette_index=color_index==0?5'd0:{entry[12:10],color_index};
    wire [13:0] out_index={tile_index[7:4],row,tile_index[3:0],pixel};
    wire stable=source_idle&&source_frame==held_frame&&confirmed_floor==held_frame;
    assign ready=phase==IDLE&&!reset;
    assign read_valid=stable&&!reset&&(phase==PAL_REQ||phase==MAP_REQ||phase==TILE_REQ);
    assign read_address=phase==PAL_REQ||phase==PAL_WAIT?16'hc000+{12'b0,pal_word}:
        phase==MAP_REQ||phase==MAP_WAIT?16'h8000+{2'b0,map_addr[14:1]}:16'h8000+{2'b0,tile_addr[14:1]};
    assign front_rgb=front_valid?(bank?image1[front_index]:image0[front_index]):0;
    task automatic abandon;begin phase<=IDLE;done<=1;rejected<=1;end endtask
    always_ff @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;done<=0;rejected<=0;publish<=0;front_valid<=0;front_frame<=0;bank<=0;blank<=0;layer_enabled<=0;held_map<=0;held_tile<=0;held_col<=0;held_row<=0;
            pal_word<=0;tile_index<=0;row<=0;pixel<=0;entry<=0;planes<=0;held_frame<=0;
        end else begin
            done<=0;rejected<=0;publish<=0;
            case(phase)
            IDLE:if(start)begin
                if(!source_idle||source_frame!=confirmed_floor||scroll_x[2:0]!=0||visible_y[2:0]!=0)abandon();
                else begin held_frame<=source_frame;blank<=force_blank;layer_enabled<=bg_enabled;held_map<=map_base;held_tile<=tile_base;held_col<=scroll_x[7:3];held_row<=visible_y[7:3];pal_word<=0;tile_index<=0;phase<=PAL_REQ;end
            end
            PAL_REQ:if(!stable)abandon();else if(read_ready)phase<=PAL_WAIT;
            PAL_WAIT:if(read_done)begin
                if(!stable||read_rejected)abandon();
                else begin
                    palette[{pal_word,1'b0}]<=read_data[14:0];
                    palette[{pal_word,1'b1}]<=read_data[30:16];
                    if(pal_word==15)phase<=MAP_REQ;else begin pal_word<=pal_word+1'b1;phase<=PAL_REQ;end
                end
            end
            MAP_REQ:if(!stable)abandon();else if(read_ready)phase<=MAP_WAIT;
            MAP_WAIT:if(read_done)begin
                if(!stable||read_rejected)abandon();
                else begin entry<=map_addr[0]?read_data[31:16]:read_data[15:0];row<=0;phase<=TILE_REQ;end
            end
            TILE_REQ:if(!stable)abandon();else if(read_ready)phase<=TILE_WAIT;
            TILE_WAIT:if(read_done)begin
                if(!stable||read_rejected)abandon();
                else begin planes<=tile_addr[0]?read_data[31:16]:read_data[15:0];pixel<=0;phase<=PIXEL;end
            end
            PIXEL:if(!stable)abandon();else begin
                if(bank)image0[out_index]<=blank?15'b0:palette[layer_enabled?palette_index:5'd0];
                else image1[out_index]<=blank?15'b0:palette[layer_enabled?palette_index:5'd0];
                if(pixel==7)begin
                    if(row==7)begin
                        if(tile_index==255)begin bank<=!bank;front_valid<=1;front_frame<=held_frame;publish<=1;done<=1;phase<=IDLE;end
                        else begin tile_index<=tile_index+1'b1;phase<=MAP_REQ;end
                    end else begin row<=row+1'b1;phase<=TILE_REQ;end
                end else pixel<=pixel+1'b1;
            end
            default:abandon();
            endcase
        end
    end
endmodule
