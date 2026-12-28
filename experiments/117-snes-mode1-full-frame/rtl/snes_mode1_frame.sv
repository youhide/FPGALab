// Immutable full 256x224 Mode 1 main-screen renderer. A per-scanline OAM
// cache excludes off-line objects, then the pixel compositor samples the
// actual confirmed BG/OBJ/CGRAM state. Refuses conservative sprite
// pressure above physical budgets instead of inventing overflow semantics.
module snes_mode1_frame(input logic clk,reset,start,
 input logic [23:0] bg_map,input logic [11:0] bg_tile,input logic [29:0] scroll_x,scroll_y,
 input logic [7:0] bg_mode,input logic [3:0] main_enable,input logic forced_blank,input logic [3:0] brightness,
 output logic busy,done,rejected,pixel_valid,output logic [7:0] pixel_x,pixel_y,output logic [14:0] pixel,
 output logic [15:0] read_address,input logic [31:0] read_data);
 localparam IDLE=0,SCAN_OBJ=1,SCAN_HIGH=2,BMAP=3,BLO=4,BHI=5,BPAL=6,OBJ=7,ROW1=8,ROW2=9,OPAL=10,OUT=11,BACKDROP=12,OPAL_READ=13;
 logic [3:0] state;
 logic [1:0] bg_index;
 logic [15:0] bg_entry;
 logic [1:0] bg_lo;
 logic [7:0] palette_address;
 logic [3:0] best_priority;
 logic [14:0] best_rgb;
 logic [6:0] scan_index;
 logic [5:0] scan_count,candidate;
 logic [6:0] tile_budget;
 logic [31:0] scan_entry,entry;
 logic [31:0] line_entries[0:31];
 logic [1:0] line_high[0:31],entry_high;
 logic [14:0] row_address;
 logic [2:0] bit_index;
 logic [1:0] low_planes;
 wire [7:0] map_cfg=bg_map[bg_index*8+:8];
 wire [3:0] tile_cfg=bg_tile[bg_index*4+:4];
 wire large_bg=bg_mode[4+bg_index];
 wire [9:0] bx=scroll_x[bg_index*10+:10]+{2'b0,pixel_x};
 wire [9:0] by=scroll_y[bg_index*10+:10]+{2'b0,pixel_y}+10'd1;
 wire [5:0] raw_tx=large_bg?bx[9:4]:bx[8:3],raw_ty=large_bg?by[9:4]:by[8:3];
 wire [5:0] tx={raw_tx[5]&&map_cfg[0],raw_tx[4:0]},ty={raw_ty[5]&&map_cfg[1],raw_ty[4:0]};
 wire [1:0] screen={1'b0,tx[5]}+(ty[5]?(map_cfg[0]?2:1):0);
 wire [14:0] map_addr={map_cfg[6:2],10'b0}+{3'b0,screen,10'b0}+{5'b0,ty[4:0],tx[4:0]};
 wire [3:0] unflipped_x=large_bg?bx[3:0]:{1'b0,bx[2:0]},unflipped_y=large_bg?by[3:0]:{1'b0,by[2:0]};
 wire [3:0] bg_x=bg_entry[14]?(large_bg?~unflipped_x:{1'b0,~unflipped_x[2:0]}):unflipped_x;
 wire [3:0] bg_y=bg_entry[15]?(large_bg?~unflipped_y:{1'b0,~unflipped_y[2:0]}):unflipped_y;
 wire [9:0] bg_char=bg_entry[9:0]+{5'b0,bg_y[3],3'b0,1'b0}+{9'b0,bg_x[3]};
 wire [14:0] bg_addr={tile_cfg[2:0],12'b0}+(bg_index==2?{2'b0,bg_char,3'b0}:{1'b0,bg_char,4'b0})+{12'b0,bg_y[2:0]};
 wire [15:0] bg_planes=bg_addr[0]?read_data[31:16]:read_data[15:0];
 wire [2:0] bg_bit=~bg_x[2:0];
 wire [1:0] bg_pair={bg_planes[8+bg_bit],bg_planes[bg_bit]};
 logic [3:0] bg_priority;
 always_comb case(bg_index)
  0:bg_priority=bg_entry[13]?9:6;
  1:bg_priority=bg_entry[13]?8:5;
  2:bg_priority=bg_entry[13]?(bg_mode[3]?11:3):1;
  default:bg_priority=0;
 endcase
 wire [1:0] scan_high=read_data[scan_index[3:0]*2+:2];
 wire [7:0] scan_dy=pixel_y-scan_entry[15:8];
 wire [4:0] scan_size=scan_high[1]?16:8;
 wire [8:0] diff_x={1'b0,pixel_x}-{entry_high[0],entry[7:0]};
 wire [7:0] diff_y=pixel_y-entry[15:8];
 wire [4:0] size=entry_high[1]?16:8;
 wire [3:0] local_x=entry[30]?4'(size-1-diff_x):diff_x[3:0];
 wire [3:0] local_y=entry[31]?4'(size-1-diff_y):diff_y[3:0];
 wire [7:0] tile={entry[23:20]+{3'b0,local_y[3]},entry[19:16]+{3'b0,local_x[3]}};
 wire [15:0] planes=row_address[0]?read_data[31:16]:read_data[15:0];
 wire [3:0] obj_color={planes[8+bit_index],planes[bit_index],low_planes};
 logic [3:0] obj_priority;
 always_comb case(entry[29:28])
  0:obj_priority=2;1:obj_priority=4;2:obj_priority=7;3:obj_priority=10;
 endcase
 assign busy=state!=IDLE;assign pixel_valid=state==OUT;
 always_comb begin
  read_address=16'hc000;
  case(state)
   SCAN_OBJ:read_address=16'hc080+{9'b0,scan_index};
   SCAN_HIGH:read_address=16'hc100+{13'b0,scan_index[6:4]};
   BMAP:read_address=16'h8000+{2'b0,map_addr[14:1]};
   BLO:read_address=16'h8000+{2'b0,bg_addr[14:1]};
   BHI:read_address=16'h8004+{2'b0,bg_addr[14:1]};
   BPAL,OPAL_READ:read_address=16'hc000+{9'b0,palette_address[7:1]};
   ROW2:read_address=16'h8000+{2'b0,row_address[14:1]};
   OPAL:read_address=16'h8004+{2'b0,row_address[14:1]};
   default:;
  endcase
 end
 task automatic finish_pixel;begin pixel<=best_rgb;state<=OUT;end endtask
 task automatic next_bg;
 begin if(bg_index==2)begin candidate<=0;state<=OBJ;end
 else begin bg_index<=bg_index+1'b1;state<=BMAP;end end endtask
 task automatic start_pixel;begin state<=BACKDROP;best_priority<=0;bg_index<=0;candidate<=0;end endtask
 task automatic next_line;begin scan_index<=0;scan_count<=0;tile_budget<=0;state<=main_enable[3]?SCAN_OBJ:BACKDROP;best_priority<=0;bg_index<=0;candidate<=0;end endtask
 task automatic next_obj;begin candidate<=candidate+1'b1;state<=OBJ;end endtask
 always_ff @(posedge clk)begin
  if(reset)begin state<=IDLE;done<=0;rejected<=0;pixel_x<=0;pixel_y<=0;pixel<=0;bg_index<=0;bg_entry<=0;bg_lo<=0;palette_address<=0;
   best_priority<=0;best_rgb<=0;scan_index<=0;scan_count<=0;candidate<=0;tile_budget<=0;scan_entry<=0;entry<=0;entry_high<=0;row_address<=0;bit_index<=0;low_planes<=0;end
  else begin
   done<=0;rejected<=0;
   case(state)
    IDLE:if(start)begin
     if(bg_mode[2:0]!=1||bg_mode[7]||forced_blank||brightness!=15)begin done<=1;rejected<=1;end
     else begin pixel_x<=0;pixel_y<=0;next_line();end
    end
    SCAN_OBJ:begin scan_entry<=read_data;state<=SCAN_HIGH;end
    SCAN_HIGH:begin
     if(scan_dy<scan_size)begin
      if(scan_count==32||tile_budget+(scan_high[1]?7'd2:7'd1)>34)begin done<=1;rejected<=1;state<=IDLE;end
      else begin line_entries[scan_count[4:0]]<=scan_entry;line_high[scan_count[4:0]]<=scan_high;scan_count<=scan_count+1'b1;tile_budget<=tile_budget+(scan_high[1]?7'd2:7'd1);
        if(scan_index==127)start_pixel();else begin scan_index<=scan_index+1'b1;state<=SCAN_OBJ;end end
     end else if(scan_index==127)start_pixel();else begin scan_index<=scan_index+1'b1;state<=SCAN_OBJ;end
    end
    BACKDROP:begin best_rgb<=read_data[14:0];state<=BMAP;end
    BMAP:if(!main_enable[bg_index])next_bg();else begin bg_entry<=map_addr[0]?read_data[31:16]:read_data[15:0];state<=BLO;end
    BLO:if(bg_index==2)begin
      if(bg_pair!=0&&bg_priority>best_priority)begin palette_address<={3'b0,bg_entry[12:10],bg_pair};state<=BPAL;end else next_bg();
     end else begin bg_lo<=bg_pair;state<=BHI;end
    BHI:if({bg_pair,bg_lo}!=0&&bg_priority>best_priority)begin palette_address<={1'b0,bg_entry[12:10],bg_pair,bg_lo};state<=BPAL;end else next_bg();
    BPAL:begin best_rgb<=palette_address[0]?read_data[30:16]:read_data[14:0];best_priority<=bg_priority;next_bg();end
    OBJ:if(candidate>=scan_count||!main_enable[3])finish_pixel();
      else begin entry<=line_entries[candidate[4:0]];entry_high<=line_high[candidate[4:0]];state<=ROW1;end
    ROW1:if(diff_x>=size)next_obj();else begin row_address<=15'({entry[24],tile}*16+local_y[2:0]);bit_index<=7-local_x[2:0];state<=ROW2;end
    ROW2:begin low_planes<={planes[8+bit_index],planes[bit_index]};state<=OPAL;end
    OPAL:if(obj_color==0)next_obj();else if(obj_priority>best_priority)begin palette_address<={1'b1,entry[27:25],obj_color};state<=OPAL_READ;end else finish_pixel();
    OPAL_READ:begin pixel<=palette_address[0]?read_data[30:16]:read_data[14:0];state<=OUT;end
    OUT:if(pixel_x==255&&pixel_y==223)begin state<=IDLE;done<=1;end else if(pixel_x==255)begin pixel_x<=0;pixel_y<=pixel_y+1'b1;next_line();end else begin pixel_x<=pixel_x+1'b1;start_pixel();end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
