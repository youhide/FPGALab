// Read-only serialized renderer of a confirmed memory image.
// OBSEL=0, full brightness, OBJ-only, 8x8 or 16x16, no priority rotation.
// No raster bus arbitration or scanline overflow model.
module snes_obj_crop(input logic clk,reset,start,
 output logic busy,done,pixel_valid,
 output logic [6:0] pixel_x,pixel_y,output logic [14:0] pixel,
 output logic [15:0] read_address,input logic [31:0] read_data);
 localparam IDLE=0,OBJ=1,HIGH=2,ROW1=3,ROW2=4,PALETTE=5,OUT=6;
 logic [2:0] state;logic [6:0] object_index;
 logic [31:0] entry;
 logic [14:0] row_address;
 logic [2:0] bit_index;
 logic [1:0] low_planes;
 logic [7:0] palette_address;
 wire [1:0] high_bits=read_data[object_index[3:0]*2+:2];
 wire [8:0] diff_x={2'b0,pixel_x}-{high_bits[0],entry[7:0]};
 wire [7:0] diff_y={1'b0,pixel_y}-entry[15:8];
 wire [4:0] size=high_bits[1]?16:8;
 wire [3:0] local_x=entry[30]?4'(size-1-diff_x):diff_x[3:0];
 wire [3:0] local_y=entry[31]?4'(size-1-diff_y):diff_y[3:0];
 wire [7:0] tile={entry[23:20]+{3'b0,local_y[3]},entry[19:16]+{3'b0,local_x[3]}};
 wire [15:0] plane_pair=row_address[0]?read_data[31:16]:read_data[15:0];
 wire [3:0] color={plane_pair[8+bit_index],plane_pair[bit_index],low_planes};
 assign busy=state!=IDLE;
 assign pixel_valid=state==OUT;
 always_comb begin
  read_address=16'hc000;
  case(state)
   OBJ:read_address=16'hc080+{9'b0,object_index};
   HIGH:read_address=16'hc100+{13'b0,object_index[6:4]};
   ROW1:read_address=16'h8000+{2'b0,row_address[14:1]};
   ROW2:read_address=16'h8004+{2'b0,row_address[14:1]};
   PALETTE:read_address=16'hc000+{9'b0,palette_address[7:1]};
   default:;
  endcase
 end
 task automatic next_object;
 begin
  if(object_index==127)begin pixel<=read_data[14:0];state<=OUT;end
  else begin object_index<=object_index+1'b1;state<=OBJ;end
 end endtask
 always_ff @(posedge clk)begin
  if(reset)begin state<=IDLE;done<=0;pixel_x<=0;pixel_y<=0;pixel<=0;
   object_index<=0;entry<=0;row_address<=0;bit_index<=0;low_planes<=0;palette_address<=0;end
  else begin
   done<=0;
   case(state)
    IDLE:if(start)begin pixel_x<=0;pixel_y<=0;object_index<=0;state<=OBJ;end
    OBJ:begin entry<=read_data;state<=HIGH;end
    HIGH:if(diff_x<size&&diff_y<size)begin
      row_address<=15'({entry[24],tile}*16+local_y[2:0]);
      bit_index<=7-local_x[2:0];state<=ROW1;
     end else if(object_index==127)begin palette_address<=0;state<=PALETTE;end else next_object();
    ROW1:begin low_planes<={plane_pair[8+bit_index],plane_pair[bit_index]};state<=ROW2;end
    ROW2:if(color!=0)begin palette_address<={1'b1,entry[27:25],color};state<=PALETTE;end
     else if(object_index==127)begin palette_address<=0;state<=PALETTE;end else next_object();
    PALETTE:begin pixel<=palette_address[0]?read_data[30:16]:read_data[14:0];state<=OUT;end
    OUT:begin
      if(pixel_x==127&&pixel_y==127)begin state<=IDLE;done<=1;end
      else begin state<=OBJ;object_index<=0;if(pixel_x==127)begin pixel_x<=0;pixel_y<=pixel_y+1'b1;end else pixel_x<=pixel_x+1'b1;end
     end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
