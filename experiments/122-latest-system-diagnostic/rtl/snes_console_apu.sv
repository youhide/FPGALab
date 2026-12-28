// Clean-room protocol boot and actual original SPC700 instruction subset.
// No Nintendo IPL image, disassembly or external firmware is used.
// ARAM reads/writes are acknowledged by the shared journal. The parent
// pauses virtual master time for each pending request.
module snes_console_apu(
 input logic clk,reset,master_tick,valid,write,input logic [23:0] address,input logic [7:0] wdata,
 output logic selected,ready,rejected,output logic [7:0] rdata,output logic fault,
 input logic frame_open,input logic [7:0] free_pages,
 output logic aram_valid,aram_write,output logic [15:0] aram_address,output logic [7:0] aram_wdata,
 input logic aram_ready,input logic [7:0] aram_rdata,output logic apu_busy,
 output logic pcm_valid,output logic signed [15:0] pcm_left,pcm_right,
 input logic restore_valid,input logic [735:0] restore_state,output logic restore_accepted,output logic [735:0] checkpoint);
 localparam CLEAR=0,CLEAR_WAIT=1,WAIT_CMD=2,TRANSFER=3,UPLOAD_WAIT=4,FETCH=5,FETCH_WAIT=6,
  OP1=7,OP1_WAIT=8,OP2=9,OP2_WAIT=10,DATA=11,DATA_WAIT=12,STORE_WAIT=13,HALT=14,FAULT=15,TRANSFER_START=16;
 logic [4:0] phase;
 logic [7:0] expected,opcode,operand,pending_value;
 logic [15:0] upload_ptr,pc,address_latch;
 logic [31:0] cpu_in,apu_out;
 logic [7:0] a,x,y,sp,psw;
 logic [2:0] cooldown;
 logic [24:0] acc;
 wire [25:0] sum={1'b0,acc}+26'd1024000;
 wire apu_tick=master_tick&&sum>=26'd21477272;
 wire [15:0] regaddr=address[15:0];
 wire [15:0] direct_page={7'b0,psw[5],spc_ram_rdata};
 wire [8:0] add_result={1'b0,a}+{1'b0,spc_ram_rdata}+{8'b0,psw[0]};
 wire [8:0] sub_result={1'b0,a}+{1'b0,~spc_ram_rdata}+{8'b0,psw[0]};
 wire [7:0] compare_result=a-spc_ram_rdata;
 wire [4:0] restored_phase=restore_state[216:212];
 logic [95:0] timer_cp;logic [383:0] dsp_cp;
 logic spc_ram_valid,spc_ram_write,spc_ram_ready,dsp_ram_valid,dsp_ram_ready,dsp_busy,mem_lock,locked_dsp;
 logic [15:0] spc_ram_address,dsp_ram_address;logic [7:0] spc_ram_wdata,spc_ram_rdata;
 wire choose_dsp=mem_lock?locked_dsp:dsp_ram_valid;
 assign aram_valid=choose_dsp?dsp_ram_valid:spc_ram_valid;
 assign aram_address=choose_dsp?dsp_ram_address:spc_ram_address;
 assign aram_write=!choose_dsp&&spc_ram_write;assign aram_wdata=spc_ram_wdata;
 assign spc_ram_ready=aram_ready&&aram_valid&&!choose_dsp;assign spc_ram_rdata=aram_rdata;
 assign dsp_ram_ready=aram_ready&&aram_valid&&choose_dsp;
 assign apu_busy=spc_ram_valid||dsp_busy||mem_lock;
 always_ff @(posedge clk)begin
  if(reset||restore_accepted)begin mem_lock<=0;locked_dsp<=0;end
  else if(aram_valid&&aram_ready)mem_lock<=0;
  else if(aram_valid&&!mem_lock)begin mem_lock<=1;locked_dsp<=choose_dsp;end
 end
 logic timer_ready,timer_rejected,timer_restored,dsp_ready,dsp_rejected,dsp_restored;logic [7:0] timer_rdata,dsp_rdata;
 wire peripheral_access=apu_tick&&!spc_ram_valid&&cooldown==0&&phase==DATA;
 wire peripheral_write=opcode!=8'he4&&opcode!=8'he5;
 wire timer_selected=address_latch==16'h00f1||(address_latch>=16'h00fa&&address_latch<=16'h00ff);
 wire dsp_selected=address_latch==16'h00f2||address_latch==16'h00f3;
 wire safe_restore=restored_phase==CLEAR||restored_phase==WAIT_CMD||restored_phase==TRANSFER||
   restored_phase==TRANSFER_START||restored_phase==FETCH||restored_phase==OP1||restored_phase==OP2||
   restored_phase==DATA||restored_phase==HALT;
 assign checkpoint={dsp_cp,timer_cp,39'b0,phase,expected,upload_ptr,cpu_in,apu_out,pc,a,x,y,sp,psw,opcode,operand,address_latch,pending_value,cooldown,acc};
 assign restore_accepted=restore_valid&&!apu_busy&&!valid&&!reset&&safe_restore&&restore_state[735:625]==0&&restore_state[608:605]==0&&restore_state[479:456]==0&&restore_state[351:326]==0&&restore_state[255:217]==0&&restore_state[24:0]<21477272;
 assign fault=phase==FAULT;
 assign selected=!address[22]&&regaddr>=16'h2140&&regaddr<=16'h217f;
 assign ready=valid&&selected&&!reset;
 assign rejected=0;
 assign rdata=apu_out[regaddr[1:0]*8+:8];
 task automatic nz(input [7:0] val);begin psw[7]<=val[7];psw[1]<=val==0;end endtask
 task automatic issue_read(input [15:0] addr,input [4:0] next);
 begin spc_ram_valid<=1;spc_ram_write<=0;spc_ram_address<=addr;phase<=next;end endtask
 task automatic issue_write(input [15:0] addr,input [7:0] data,input [4:0] next);
 begin
  if(!frame_open||free_pages==0)phase<=FAULT;
  else begin spc_ram_valid<=1;spc_ram_write<=1;spc_ram_address<=addr;spc_ram_wdata<=data;phase<=next;end
 end endtask
 task automatic upload_byte;
 begin
  if(upload_ptr>=16'h00f0&&upload_ptr<=16'h00ff)phase<=FAULT;
  else issue_write(upload_ptr,cpu_in[15:8],UPLOAD_WAIT);
 end endtask
 task automatic command_start;
 begin
  apu_out[7:0]<=cpu_in[7:0];upload_ptr<=cpu_in[31:16];expected<=0;
  if(cpu_in[15:8]==0&&(cpu_in[31:16]>=16'hffc0||(cpu_in[31:16]>=16'h00f0&&cpu_in[31:16]<=16'h00ff)))phase<=FAULT;
  else if(cpu_in[15:8]==0)begin pc<=cpu_in[31:16];a<=0;x<=0;y<=0;sp<=8'hef;psw<=2;cooldown<=0;phase<=FETCH;end
  else phase<=TRANSFER_START;
 end endtask
 task automatic branch(input logic take,input [7:0] offset);
 begin if(take)begin pc<=pc+16'd1+{{8{offset[7]}},offset};cooldown<=2;end phase<=FETCH;end endtask
 always_ff @(posedge clk)begin
  if(reset)begin
   phase<=CLEAR;expected<=0;upload_ptr<=0;cpu_in<=0;apu_out<=0;pc<=0;a<=0;x<=0;y<=0;sp<=8'hef;psw<=0;
   opcode<=0;operand<=0;address_latch<=0;pending_value<=0;cooldown<=0;acc<=0;
   spc_ram_valid<=0;spc_ram_write<=0;spc_ram_address<=0;spc_ram_wdata<=0;
  end else if(restore_accepted)begin
   acc<=restore_state[24:0];
   cooldown<=restore_state[27:25];
   pending_value<=restore_state[35:28];
   address_latch<=restore_state[51:36];
   operand<=restore_state[59:52];
   opcode<=restore_state[67:60];
   psw<=restore_state[75:68];
   sp<=restore_state[83:76];
   y<=restore_state[91:84];
   x<=restore_state[99:92];
   a<=restore_state[107:100];
   pc<=restore_state[123:108];
   apu_out<=restore_state[155:124];
   cpu_in<=restore_state[187:156];
   upload_ptr<=restore_state[203:188];
   expected<=restore_state[211:204];
   phase<=restore_state[216:212];
   spc_ram_valid<=0;spc_ram_write<=0;spc_ram_address<=0;spc_ram_wdata<=0;
  end else begin
   if(master_tick)acc<=apu_tick?25'(sum-26'd21477272):sum[24:0];
   if(ready&&write)cpu_in[regaddr[1:0]*8+:8]<=wdata;
   if(spc_ram_valid&&spc_ram_ready)begin
    spc_ram_valid<=0;
    case(phase)
     CLEAR_WAIT:if(upload_ptr==16'h00ef)begin apu_out[15:0]<=16'hbbaa;phase<=WAIT_CMD;end
       else begin upload_ptr<=upload_ptr+1'b1;phase<=CLEAR;end
     UPLOAD_WAIT:begin apu_out[7:0]<=expected;expected<=expected+1'b1;upload_ptr<=upload_ptr+1'b1;phase<=TRANSFER;end
     FETCH_WAIT:begin
      opcode<=spc_ram_rdata;pc<=pc+1'b1;
      case(spc_ram_rdata)
       8'he8,8'hcd,8'h8d,8'hc4,8'he4,8'h8f,8'he5,8'hc5,8'h88,8'ha8,8'h48,8'h68,8'h28,8'h08,
       8'h2f,8'hf0,8'hd0,8'h5f:phase<=OP1;
       8'h60:begin psw[0]<=0;cooldown<=1;phase<=FETCH;end
       8'h80:begin psw[0]<=1;cooldown<=1;phase<=FETCH;end
       8'h20:begin psw[5]<=0;cooldown<=1;phase<=FETCH;end
       8'h40:begin psw[5]<=1;cooldown<=1;phase<=FETCH;end
       8'hbc:begin a<=a+1'b1;nz(a+1'b1);cooldown<=1;phase<=FETCH;end
       8'h9c:begin a<=a-1'b1;nz(a-1'b1);cooldown<=1;phase<=FETCH;end
       8'h5d:begin x<=a;nz(a);cooldown<=1;phase<=FETCH;end
       8'h7d:begin a<=x;nz(x);cooldown<=1;phase<=FETCH;end
       8'hfd:begin y<=a;nz(a);cooldown<=1;phase<=FETCH;end
       8'hdd:begin a<=y;nz(y);cooldown<=1;phase<=FETCH;end
       8'h00:begin cooldown<=1;phase<=FETCH;end
       8'hef,8'hff:phase<=HALT;
       default:phase<=FAULT;
      endcase
     end
     OP1_WAIT:begin
      pc<=pc+1'b1;operand<=spc_ram_rdata;phase<=FETCH;
      case(opcode)
       8'he8:begin a<=spc_ram_rdata;nz(spc_ram_rdata);end
       8'hcd:begin x<=spc_ram_rdata;nz(spc_ram_rdata);end
       8'h8d:begin y<=spc_ram_rdata;nz(spc_ram_rdata);end
       8'hc4:begin address_latch<=direct_page;pending_value<=a;phase<=DATA;end
       8'he4:begin address_latch<=direct_page;phase<=DATA;end
       8'h8f,8'he5,8'hc5,8'h5f:phase<=OP2;
       8'h88:begin
        a<=add_result[7:0];nz(add_result[7:0]);psw[0]<=add_result[8];
        psw[3]<=({1'b0,a[3:0]}+{1'b0,spc_ram_rdata[3:0]}+{4'b0,psw[0]})>15;
        psw[6]<=~(a[7]^spc_ram_rdata[7])&(a[7]^add_result[7]);
       end
       8'ha8:begin
        a<=sub_result[7:0];nz(sub_result[7:0]);psw[0]<=sub_result[8];
        psw[3]<=({1'b0,a[3:0]}+{1'b0,~spc_ram_rdata[3:0]}+{4'b0,psw[0]})>15;
        psw[6]<=(a[7]^spc_ram_rdata[7])&(a[7]^sub_result[7]);
       end
       8'h48:begin a<=a^spc_ram_rdata;nz(a^spc_ram_rdata);end
       8'h28:begin a<=a&spc_ram_rdata;nz(a&spc_ram_rdata);end
       8'h08:begin a<=a|spc_ram_rdata;nz(a|spc_ram_rdata);end
       8'h68:begin nz(compare_result);psw[0]<=a>=spc_ram_rdata;end
       8'h2f:branch(1,spc_ram_rdata);
       8'hf0:branch(psw[1],spc_ram_rdata);
       8'hd0:branch(!psw[1],spc_ram_rdata);
       default:phase<=FAULT;
      endcase
     end
     OP2_WAIT:begin
      pc<=pc+1'b1;phase<=DATA;
      case(opcode)
       8'h8f:begin address_latch<=direct_page;pending_value<=operand;end
       8'he5:address_latch<={spc_ram_rdata,operand};
       8'hc5:begin address_latch<={spc_ram_rdata,operand};pending_value<=a;end
       8'h5f:begin pc<={spc_ram_rdata,operand};phase<=FETCH;end
       default:phase<=FAULT;
      endcase
     end
     DATA_WAIT:begin a<=spc_ram_rdata;nz(spc_ram_rdata);phase<=FETCH;end
     STORE_WAIT:phase<=FETCH;
     default:phase<=FAULT;
    endcase
   end else if(apu_tick&&!spc_ram_valid)begin
    if(cooldown!=0)cooldown<=cooldown-1'b1;
    else case(phase)
     CLEAR:issue_write(upload_ptr,0,CLEAR_WAIT);
     WAIT_CMD:if(cpu_in[7:0]==8'hcc)command_start();
     TRANSFER_START:if(cpu_in[7:0]==0)upload_byte();
     TRANSFER:if(cpu_in[7:0]==expected)upload_byte();
       else if(cpu_in[7:0]==(expected==8'hff ? 8'd1:expected+1'b1))command_start();
     FETCH:issue_read(pc,FETCH_WAIT);
     OP1:issue_read(pc,OP1_WAIT);
     OP2:issue_read(pc,OP2_WAIT);
     DATA:if(address_latch>=16'h00f0&&address_latch<=16'h00ff)begin
      if(address_latch>=16'h00f4&&address_latch<=16'h00f7)begin
       if(opcode==8'he4||opcode==8'he5)begin a<=cpu_in[address_latch[1:0]*8+:8];nz(cpu_in[address_latch[1:0]*8+:8]);end
       else apu_out[address_latch[1:0]*8+:8]<=pending_value;
       phase<=FETCH;
      end else if(timer_selected)begin
       if(!timer_ready||timer_rejected)phase<=FAULT;
       else begin
        if(!peripheral_write)begin a<=timer_rdata;nz(timer_rdata);end
        else if(address_latch==16'h00f1)begin if(pending_value[4])cpu_in[15:0]<=0;if(pending_value[5])cpu_in[31:16]<=0;end
        phase<=FETCH;
       end
      end else if(dsp_selected)begin
       if(!dsp_ready||dsp_rejected)phase<=FAULT;
       else begin if(!peripheral_write)begin a<=dsp_rdata;nz(dsp_rdata);end phase<=FETCH;end
      end else phase<=FAULT;
     end else if(opcode==8'he4||opcode==8'he5)issue_read(address_latch,DATA_WAIT);
     else issue_write(address_latch,pending_value,STORE_WAIT);
     HALT:;
     default:phase<=FAULT;
    endcase
   end
  end
 end
 snes_spc_timers timers(clk,reset,apu_tick&&phase!=HALT&&phase!=FAULT,peripheral_access&&timer_selected,peripheral_write,address_latch[3:0],pending_value,
   timer_ready,timer_rejected,timer_rdata,restore_accepted,restore_state[351:256],timer_restored,timer_cp);
 snes_live_dsp dsp(clk,reset,apu_tick,peripheral_access&&dsp_selected,peripheral_write,address_latch[0],pending_value,
   dsp_ready,dsp_rejected,dsp_rdata,dsp_busy,dsp_ram_valid,dsp_ram_address,dsp_ram_ready,aram_rdata,
   pcm_valid,pcm_left,pcm_right,restore_accepted,restore_state[735:352],dsp_restored,dsp_cp);
endmodule
