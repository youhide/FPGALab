// Mode 1 main-screen configuration for three BGs + OBJ.
// BG4, subscreen, color math, mosaic, interlace/overscan remain refused.
module snes_mode1_regs(input logic clk,reset,valid,write,input logic [23:0] address,input logic [7:0] wdata,
 output logic selected,ready,rejected,output logic [23:0] bg_map,output logic [11:0] bg_tile,
 output logic [29:0] scroll_x,scroll_y,output logic [7:0] bg_mode,output logic [3:0] main_enable,
 input logic restore_valid,input logic [159:0] restore_state,output logic restore_accepted,output logic [159:0] checkpoint);
 logic [47:0] raw_x,raw_y;
 logic [7:0] prev;
 wire [15:0] regaddr=address[15:0];
 // main_enable is BG1..BG3 bits 0..2, OBJ bit3.
 function automatic logic mode_ok(input [7:0] value);
  mode_ok=value[2:0]==1&&!value[7];
 endfunction
 assign checkpoint={8'b0,bg_mode,main_enable,prev,bg_map,bg_tile,raw_x,raw_y};
 assign restore_accepted=restore_valid&&!valid&&!reset&&restore_state[159:152]==0&&
    (restore_state[151:144]==0||mode_ok(restore_state[151:144]));
 for(genvar i=0;i<3;i++)begin
  assign scroll_x[i*10+:10]=raw_x[i*16+:10];
  assign scroll_y[i*10+:10]=raw_y[i*16+:10];
 end
 always_comb begin
  selected=0;ready=0;rejected=0;
  if(!address[22])case(regaddr)
   16'h2105,16'h2107,16'h2108,16'h2109,16'h210b,16'h210c,
   16'h210d,16'h210e,16'h210f,16'h2110,16'h2111,16'h2112,
   16'h212c,16'h212d,16'h2130,16'h2131,16'h2133:selected=1;
   default:;
  endcase
  if(valid&&selected&&!reset)begin
   if(!write)rejected=1;
   else case(regaddr)
    16'h2105:ready=mode_ok(wdata);
    16'h2107,16'h2108,16'h2109,16'h210b,16'h210d,16'h210e,16'h210f,16'h2110,16'h2111,16'h2112:ready=1;
    16'h210c:ready=wdata[7:4]==0;
    16'h212c:ready=(wdata&8'he8)==0;
    16'h212d,16'h2130,16'h2131,16'h2133:ready=wdata==0;
    default:ready=0;
   endcase
   if(write&&!ready)rejected=1;
  end
 end
 always_ff @(posedge clk)begin
  if(reset)begin bg_map<=0;bg_tile<=0;raw_x<=0;raw_y<=0;prev<=0;bg_mode<=0;main_enable<=0;end
  else if(restore_accepted){bg_mode,main_enable,prev,bg_map,bg_tile,raw_x,raw_y}<=restore_state[151:0];
  else if(valid&&selected&&ready)case(regaddr)
   16'h2105:bg_mode<=wdata;
   16'h2107:bg_map[7:0]<=wdata;
   16'h2108:bg_map[15:8]<=wdata;
   16'h2109:bg_map[23:16]<=wdata;
   16'h210b:bg_tile[7:0]<=wdata;
   16'h210c:bg_tile[11:8]<=wdata[3:0];
   16'h210d:begin raw_x[15:0]<={wdata,prev[7:3],raw_x[10:8]};prev<=wdata;end
   16'h210e:begin raw_y[15:0]<={wdata,prev};prev<=wdata;end
   16'h210f:begin raw_x[31:16]<={wdata,prev[7:3],raw_x[26:24]};prev<=wdata;end
   16'h2110:begin raw_y[31:16]<={wdata,prev};prev<=wdata;end
   16'h2111:begin raw_x[47:32]<={wdata,prev[7:3],raw_x[42:40]};prev<=wdata;end
   16'h2112:begin raw_y[47:32]<={wdata,prev};prev<=wdata;end
   16'h212c:main_enable<={wdata[4],wdata[2:0]};
   default:;
  endcase
 end
endmodule
