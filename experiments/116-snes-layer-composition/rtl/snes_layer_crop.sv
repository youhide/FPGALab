// Confirmed raster crop with 2bpp Mode 0 or 4bpp Mode 1 BG1 plus OBJ.
// Serialized immutable memory reader. No real-time raster or other BG layers.
module snes_layer_crop(input logic clk,reset,start,
 input logic bg_enabled,obj_enabled,mode1,
 input logic [14:0] bg_map_base,bg_tile_base,
 input logic [9:0] scroll_x,scroll_y,
 output logic busy,done,pixel_valid,
 output logic [6:0] pixel_x,pixel_y,output logic [14:0] pixel,
 output logic [15:0] read_address,input logic [31:0] read_data);
 localparam IDLE=0,BMAP=1,BLO=2,BHI=3,BPAL=4,OBJ=5,HIGH=6,ROW1=7,ROW2=8,PALETTE=9,OUT=10;
 logic [3:0] state;logic [6:0] object_index;
 logic [31:0] entry;
 logic [14:0] row_address;
 logic [2:0] bit_index;
 logic [1:0] low_planes,bg_lo;
 logic [7:0] palette_address,bg_palette_address;
 logic [15:0] bg_entry;
 logic [14:0] bg_rgb;
 logic bg_opaque,bg_high;
 wire [7:0] bx=8'(scroll_x+pixel_x),by=8'(scroll_y+pixel_y+1);
 wire [14:0] map_addr=bg_map_base+{5'b0,by[7:3],bx[7:3]};
 wire [2:0] bg_col=bg_entry[14]?~bx[2:0]:bx[2:0];
 wire [2:0] bg_row=bg_entry[15]?~by[2:0]:by[2:0];
 wire [14:0] bg_addr=bg_tile_base+(mode1?{1'b0,bg_entry[9:0],4'b0}:{2'b0,bg_entry[9:0],3'b0})+{12'b0,bg_row};
 wire [15:0] bg_planes=bg_addr[0]?read_data[31:16]:read_data[15:0];
 wire [2:0] bg_bit=~bg_col;
 wire [1:0] bg_pair={bg_planes[8+bg_bit],bg_planes[bg_bit]};
 wire [1:0] high_bits=read_data[object_index[3:0]*2+:2];
 wire [8:0] diff_x={2'b0,pixel_x}-{high_bits[0],entry[7:0]};
 wire [7:0] diff_y={1'b0,pixel_y}-entry[15:8];
 wire [4:0] size=high_bits[1]?16:8;
 wire [3:0] local_x=entry[30]?4'(size-1-diff_x):diff_x[3:0];
 wire [3:0] local_y=entry[31]?4'(size-1-diff_y):diff_y[3:0];
 wire [7:0] tile={entry[23:20]+{3'b0,local_y[3]},entry[19:16]+{3'b0,local_x[3]}};
 wire [15:0] plane_pair=row_address[0]?read_data[31:16]:read_data[15:0];
 wire [3:0] color={plane_pair[8+bit_index],plane_pair[bit_index],low_planes};
 // Priority ladder for BG1 + OBJ in Mode 0 or Mode 1:
 // OBJ3 > BG1.high > OBJ2 > BG1.low > OBJ1 > OBJ0.
 wire obj_over_bg=!bg_opaque||entry[29:28]==3||(!bg_high&&entry[29:28]==2);
 assign busy=state!=IDLE;assign pixel_valid=state==OUT;
 always_comb begin
  read_address=16'hc000;
  case(state)
   BMAP:read_address=16'h8000+{2'b0,map_addr[14:1]};
   BLO:read_address=16'h8000+{2'b0,bg_addr[14:1]};
   BHI:read_address=16'h8004+{2'b0,bg_addr[14:1]};
   BPAL:read_address=16'hc000+{9'b0,bg_palette_address[7:1]};
   OBJ:read_address=16'hc080+{9'b0,object_index};
   HIGH:read_address=16'hc100+{13'b0,object_index[6:4]};
   ROW1:read_address=16'h8000+{2'b0,row_address[14:1]};
   ROW2:read_address=16'h8004+{2'b0,row_address[14:1]};
   PALETTE:read_address=16'hc000+{9'b0,palette_address[7:1]};
   default:;
  endcase
 end
 task automatic background_out;begin pixel<=bg_rgb;state<=OUT;end endtask
 task automatic next_object;begin if(object_index==127)background_out();else begin object_index<=object_index+1'b1;state<=OBJ;end end endtask
 task automatic next_pixel;begin state<=bg_enabled?BMAP:BPAL;bg_opaque<=0;bg_palette_address<=0;object_index<=0;end endtask
 always_ff @(posedge clk)begin
  if(reset)begin state<=IDLE;done<=0;pixel_x<=0;pixel_y<=0;pixel<=0;object_index<=0;entry<=0;row_address<=0;
    bit_index<=0;low_planes<=0;palette_address<=0;bg_palette_address<=0;bg_entry<=0;bg_rgb<=0;bg_lo<=0;bg_high<=0;bg_opaque<=0;end
  else begin
   done<=0;
   case(state)
    IDLE:if(start)begin pixel_x<=0;pixel_y<=0;next_pixel();end
    BMAP:begin bg_entry<=map_addr[0]?read_data[31:16]:read_data[15:0];state<=BLO;end
    BLO:begin
      bg_high<=bg_entry[13];
      if(mode1)begin bg_lo<=bg_pair;state<=BHI;end
      else begin bg_opaque<=bg_pair!=0;bg_palette_address<=bg_pair==0?0:{3'b0,bg_entry[12:10],bg_pair};state<=BPAL;end
    end
    BHI:begin bg_opaque<={bg_pair,bg_lo}!=0;bg_palette_address<={bg_pair,bg_lo}==0?0:{1'b0,bg_entry[12:10],bg_pair,bg_lo};state<=BPAL;end
    BPAL:begin bg_rgb<=bg_palette_address[0]?read_data[30:16]:read_data[14:0];
      if(obj_enabled)state<=OBJ;else begin pixel<=bg_palette_address[0]?read_data[30:16]:read_data[14:0];state<=OUT;end end
    OBJ:begin entry<=read_data;state<=HIGH;end
    HIGH:if(diff_x<size&&diff_y<size)begin row_address<=15'({entry[24],tile}*16+local_y[2:0]);bit_index<=7-local_x[2:0];state<=ROW1;end else next_object();
    ROW1:begin low_planes<={plane_pair[8+bit_index],plane_pair[bit_index]};state<=ROW2;end
    ROW2:if(color!=0)begin if(obj_over_bg)begin palette_address<={1'b1,entry[27:25],color};state<=PALETTE;end else background_out();end else next_object();
    PALETTE:begin pixel<=palette_address[0]?read_data[30:16]:read_data[14:0];state<=OUT;end
    OUT:if(pixel_x==127&&pixel_y==127)begin state<=IDLE;done<=1;end
     else begin next_pixel();if(pixel_x==127)begin pixel_x<=0;pixel_y<=pixel_y+1'b1;end else pixel_x<=pixel_x+1'b1;end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
