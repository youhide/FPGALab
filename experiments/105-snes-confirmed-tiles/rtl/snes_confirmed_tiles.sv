// Diagnostic 4x4 tilemap snapshot (32x32 RGB555). A full raster or
// PPU mode compositor is outside this module. Sources may be inspected
// only at a confirmed, stable boundary; complete-image publication is atomic.
module snes_confirmed_tiles(
    input logic clk,reset,
    input logic start,
    input logic source_idle,
    input logic [31:0] source_frame,confirmed_floor,
    input logic [14:0] tilemap_base,tile_base,
    input logic force_blank,
    output logic ready,done,rejected,publish,
    output logic read_valid,
    output logic [15:0] read_address,
    input logic read_ready,read_done,read_rejected,
    input logic [31:0] read_data,
    output logic front_valid,
    output logic [31:0] front_frame,
    input logic [9:0] front_index,
    output logic [14:0] front_rgb
);
    localparam IDLE=0,MAP_REQ=1,MAP_WAIT=2,TILE_REQ=3,TILE_WAIT=4,PAL_REQ=5,PAL_WAIT=6,STORE=7;
    logic [2:0] phase;
    logic [9:0] pixel_index;
    logic [14:0] map_base,chr_base;
    logic blank;
    logic [31:0] held_frame;
    logic [15:0] tile_entry,planes;
    logic [14:0] color;
    logic bank;
    logic [14:0] image0[0:1023],image1[0:1023];
    wire [4:0] x=pixel_index[4:0],y=pixel_index[9:5];
    wire [14:0] map_word=map_base+{11'b0,y[4:3],x[4:3]};
    wire [2:0] px=tile_entry[14]?3'd7-x[2:0]:x[2:0];
    wire [2:0] py=tile_entry[15]?3'd7-y[2:0]:y[2:0];
    wire [14:0] chr_word=chr_base+{2'b0,tile_entry[9:0],3'b0}+{12'b0,py};
    wire [2:0] bit_index=3'd7-px;
    wire [1:0] color_index={planes[{1'b1,bit_index}],planes[{1'b0,bit_index}]};
    wire [7:0] palette_index=color_index==0?8'd0:{3'b0,tile_entry[12:10],color_index};
    wire stable=source_idle&&source_frame==held_frame&&confirmed_floor==held_frame;
    assign ready=phase==IDLE&&!reset;
    assign front_rgb=front_valid?(bank?image1[front_index]:image0[front_index]):0;
    assign read_valid=stable&&!reset&&(phase==MAP_REQ||phase==TILE_REQ||phase==PAL_REQ);
    always_comb begin
        read_address=0;
        case(phase)
            MAP_REQ,MAP_WAIT:read_address=16'h8000+{2'b0,map_word[14:1]};
            TILE_REQ,TILE_WAIT:read_address=16'h8000+{2'b0,chr_word[14:1]};
            PAL_REQ,PAL_WAIT:read_address=16'hc000+{9'b0,palette_index[7:1]};
            default:;
        endcase
    end
    task automatic abandon;
        begin phase<=IDLE;done<=1;rejected<=1;end
    endtask
    always_ff @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;pixel_index<=0;held_frame<=0;map_base<=0;chr_base<=0;blank<=0;
            tile_entry<=0;planes<=0;color<=0;bank<=0;front_valid<=0;front_frame<=0;
            done<=0;rejected<=0;publish<=0;
        end else begin
            done<=0;rejected<=0;publish<=0;
            case(phase)
            IDLE:if(start)begin
                if(!source_idle||source_frame!=confirmed_floor)abandon();
                else begin held_frame<=source_frame;map_base<=tilemap_base;chr_base<=tile_base;
                    blank<=force_blank;pixel_index<=0;phase<=MAP_REQ;end
            end
            MAP_REQ:if(!stable)abandon();else if(read_ready)phase<=MAP_WAIT;
            MAP_WAIT:if(read_done)begin
                if(read_rejected||!stable)abandon();
                else begin tile_entry<=map_word[0]?read_data[31:16]:read_data[15:0];phase<=TILE_REQ;end
            end
            TILE_REQ:if(!stable)abandon();else if(read_ready)phase<=TILE_WAIT;
            TILE_WAIT:if(read_done)begin
                if(read_rejected||!stable)abandon();
                else begin planes<=chr_word[0]?read_data[31:16]:read_data[15:0];phase<=PAL_REQ;end
            end
            PAL_REQ:if(!stable)abandon();else if(read_ready)phase<=PAL_WAIT;
            PAL_WAIT:if(read_done)begin
                if(read_rejected||!stable)abandon();
                else begin color<=blank?15'b0:(palette_index[0]?read_data[30:16]:read_data[14:0]);phase<=STORE;end
            end
            STORE:if(!stable)abandon();else begin
                if(bank)image0[pixel_index]<=color;else image1[pixel_index]<=color;
                if(pixel_index==1023)begin bank<=!bank;front_valid<=1;front_frame<=held_frame;
                    done<=1;publish<=1;phase<=IDLE;end
                else begin pixel_index<=pixel_index+1'b1;phase<=MAP_REQ;end
            end
            default:abandon();
            endcase
        end
    end
endmodule
