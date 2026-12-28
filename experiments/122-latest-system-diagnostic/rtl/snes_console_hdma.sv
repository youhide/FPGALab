// Retained direct/indirect HDMA table walker, eight channels in fixed order.
// Nominal event timing: separate scheduler asserts field-init and HBlank.
// B bus is deliberately limited to modeled PPU background scroll registers.
module snes_console_hdma(
 input logic clk,reset,advance,mm_valid,mm_write,input logic [23:0] mm_address,input logic [7:0] mm_wdata,
 output logic mm_selected,mm_ready,mm_rejected,output logic [7:0] mm_rdata,output logic [7:0] enabled,
 input logic [455:0] dma_config,input logic field_init,line_event,bus_idle,vblank,
 output logic block_cpu,bus_owner,fault,master_tick,bus_valid,bus_write,
 output logic [23:0] bus_address,output logic [7:0] bus_wdata,input logic bus_ready,bus_rejected,input logic [7:0] bus_rdata,
 input logic restore_valid,input logic [415:0] restore_state,output logic restore_accepted,output logic [415:0] checkpoint);
 localparam IDLE=0,SELECT=1,DESC_DELAY=2,DESC=3,ILO_DELAY=4,ILO=5,IHI_DELAY=6,IHI=7,DATA_DELAY=8,DATA=9,WRITE=10,FINISH=11,FAULT=12,GLOBAL_DELAY=13,CHANNEL_DELAY=14;
 logic [3:0] phase;logic [4:0] delay_left;
 logic [7:0] active,pending;
 logic [2:0] channel;
 logic [1:0] byte_index;
 logic terminating;
 logic [7:0] held,ibank[0:7];
 logic [15:0] table_ptr[0:7],indirect_ptr[0:7];
 logic [7:0] remaining[0:7];logic repeat_line[0:7];
 wire [15:0] regaddr=mm_address[15:0];
 wire [2:0] reg_channel=regaddr[6:4];wire [3:0] reg_index=regaddr[3:0];
 wire [7:0] dmap[0:7],bbad[0:7],abank[0:7];
 wire [15:0] a1t[0:7];
 function automatic [1:0] pattern(input [2:0] mode,input [1:0] i);
  case(mode)
   0,2,6:pattern=0;1,5:pattern={1'b0,i[0]};3,7:pattern={1'b0,i[1]};4:pattern=i;default:pattern=0;
  endcase
 endfunction
 function automatic [2:0] length(input [2:0] mode);
  case(mode)0:length=1;1,2,6:length=2;default:length=4;endcase
 endfunction
 logic admission;integer j,k;
 always_comb begin
  admission=1;k=0;
  for(j=0;j<8;j=j+1)if(mm_wdata[j])begin
   if(dmap[j][7])admission=0;
   for(k=0;k<4;k=k+1)if(k<length(dmap[j][2:0])&&(bbad[j]+pattern(dmap[j][2:0],k[1:0])<8'h0d||bbad[j]+pattern(dmap[j][2:0],k[1:0])>8'h12))admission=0;
  end
 end
 generate for(genvar n=0;n<8;n++)begin
  assign {dmap[n],bbad[n],abank[n],a1t[n]}=dma_config[n*56+16+:40];
  assign checkpoint[n*49+:49]={repeat_line[n],remaining[n],ibank[n],indirect_ptr[n],table_ptr[n]};
 end endgenerate
 assign checkpoint[415:392]={8'b0,enabled,active};
 assign block_cpu=pending!=0||phase!=IDLE;
 assign bus_owner=phase!=IDLE&&phase!=FAULT;
 assign fault=phase==FAULT;
 assign master_tick=advance&&(phase==GLOBAL_DELAY||phase==CHANNEL_DELAY||phase==DESC_DELAY||phase==ILO_DELAY||phase==IHI_DELAY||phase==DATA_DELAY);
 assign bus_valid=phase==DESC||phase==ILO||phase==IHI||phase==DATA||phase==WRITE;
 assign bus_write=phase==WRITE;
 assign bus_address=bus_write?{8'b0,8'h21,8'(bbad[channel]+pattern(dmap[channel][2:0],byte_index))}:
    (phase==DATA&&dmap[channel][6])?{ibank[channel],indirect_ptr[channel]}:{abank[channel],table_ptr[channel]};
 assign bus_wdata=held;
 wire [7:0] restored_enabled=restore_state[407:400],restored_active=restore_state[399:392];
 wire [7:0] canonical_count;
 for(genvar r=0;r<8;r++)assign canonical_count[r]=restore_state[r*49+40+:8]<=128;
 assign restore_accepted=restore_valid&&!block_cpu&&!mm_valid&&!reset&&restore_state[415:408]==0&&(restored_active&~restored_enabled)==0&&(&canonical_count);
 logic [2:0] lowest;
 always_comb begin lowest=0;for(integer i=7;i>=0;i--)if(pending[i])lowest=i[2:0];end
 always_comb begin
  mm_selected=0;mm_ready=0;mm_rejected=0;mm_rdata=0;
  if(!mm_address[22]&&(regaddr==16'h420c||(regaddr>=16'h4305&&regaddr<=16'h437a&&((reg_index>=7&&reg_index<=10)||((reg_index==5||reg_index==6)&&enabled[reg_channel]&&dmap[reg_channel][6])))))mm_selected=1;
  if(mm_valid&&mm_selected&&!reset)begin
   if(block_cpu)mm_rejected=1;
   else if(regaddr==16'h420c)begin mm_ready=mm_write&&admission&&(vblank||mm_wdata==0);mm_rejected=!mm_ready;end
   else if(mm_write)begin mm_ready=reg_index==7&&!enabled[reg_channel];mm_rejected=!mm_ready;end
   else begin mm_ready=1;case(reg_index)
     5:mm_rdata=indirect_ptr[reg_channel][7:0];6:mm_rdata=indirect_ptr[reg_channel][15:8];7:mm_rdata=ibank[reg_channel];8:mm_rdata=table_ptr[reg_channel][7:0];9:mm_rdata=table_ptr[reg_channel][15:8];
     10:mm_rdata={repeat_line[reg_channel],remaining[reg_channel][6:0]};default:mm_rdata=0;endcase end
  end
 end
 task automatic data_start;begin byte_index<=0;delay_left<=8;phase<=DATA_DELAY;end endtask
 integer i;
 always_ff @(posedge clk)begin
  if(reset)begin phase<=IDLE;delay_left<=0;enabled<=0;active<=0;pending<=0;channel<=0;byte_index<=0;held<=0;terminating<=0;
   for(i=0;i<8;i++)begin ibank[i]<=0;table_ptr[i]<=0;indirect_ptr[i]<=0;remaining[i]<=0;repeat_line[i]<=0;end
  end else if(restore_accepted)begin
   enabled<=restore_state[407:400];active<=restore_state[399:392];
   for(i=0;i<8;i++)begin
     repeat_line[i]<=restore_state[i*49+48];
     remaining[i]<=restore_state[i*49+40+:8];
     ibank[i]<=restore_state[i*49+32+:8];
     indirect_ptr[i]<=restore_state[i*49+16+:16];
     table_ptr[i]<=restore_state[i*49+:16];
   end
  end else if((field_init||line_event)&&block_cpu)phase<=FAULT;
  else begin
   if(mm_valid&&mm_selected&&mm_ready&&mm_write)begin
    if(regaddr==16'h420c)begin enabled<=mm_wdata;active<=active&mm_wdata;end
    else ibank[reg_channel]<=mm_wdata;
   end
   if(field_init)begin active<=enabled;for(i=0;i<8;i++)begin table_ptr[i]<=a1t[i];remaining[i]<=0;repeat_line[i]<=0;indirect_ptr[i]<=0;end end
   if(vblank&&!block_cpu)active<=0;
   if(line_event)pending<=active;
   case(phase)
    IDLE:if(pending!=0&&bus_idle)begin delay_left<=18;phase<=GLOBAL_DELAY;end
    GLOBAL_DELAY:if(advance)begin delay_left<=delay_left-1'b1;if(delay_left==1)phase<=SELECT;end
    SELECT:if(pending==0)phase<=IDLE;
      else begin channel<=lowest;delay_left<=8;phase<=CHANNEL_DELAY;end
    CHANNEL_DELAY:if(advance)begin delay_left<=delay_left-1'b1;if(delay_left==1)begin
       if(remaining[channel]==0)begin delay_left<=8;phase<=DESC_DELAY;end
       else if(repeat_line[channel])data_start();else phase<=FINISH;
      end end
    DESC_DELAY,ILO_DELAY,IHI_DELAY,DATA_DELAY:if(advance)begin delay_left<=delay_left-1'b1;if(delay_left==1)phase<=phase+1'b1;end
    DESC:if(bus_rejected)phase<=FAULT;else if(bus_ready)begin
      table_ptr[channel]<=table_ptr[channel]+1'b1;
      if(bus_rdata==0)begin
       repeat_line[channel]<=0;remaining[channel]<=0;
       if(dmap[channel][6])begin
        terminating<=1;delay_left<=8;
        if((active&(8'hfe<<channel))==0)begin indirect_ptr[channel][7:0]<=0;phase<=IHI_DELAY;end
        else phase<=ILO_DELAY;
       end else begin active[channel]<=0;pending[channel]<=0;phase<=SELECT;end
      end
      else begin terminating<=0;remaining[channel]<=bus_rdata[6:0]==0?8'd128:{1'b0,bus_rdata[6:0]};repeat_line[channel]<=bus_rdata[7];
       if(dmap[channel][6])begin delay_left<=8;phase<=ILO_DELAY;end else data_start();end
     end
    ILO:if(bus_rejected)phase<=FAULT;else if(bus_ready)begin indirect_ptr[channel][7:0]<=bus_rdata;table_ptr[channel]<=table_ptr[channel]+1'b1;delay_left<=8;phase<=IHI_DELAY;end
    IHI:if(bus_rejected)phase<=FAULT;else if(bus_ready)begin indirect_ptr[channel][15:8]<=bus_rdata;table_ptr[channel]<=table_ptr[channel]+1'b1;
     if(terminating)begin terminating<=0;active[channel]<=0;pending[channel]<=0;phase<=SELECT;end else data_start();end
    DATA:if(bus_rejected)phase<=FAULT;else if(bus_ready)begin held<=bus_rdata;
     if(dmap[channel][6])indirect_ptr[channel]<=indirect_ptr[channel]+1'b1;else table_ptr[channel]<=table_ptr[channel]+1'b1;
     phase<=WRITE;end
    WRITE:if(bus_rejected)phase<=FAULT;else if(bus_ready)begin
     if({1'b0,byte_index}+3'd1==length(dmap[channel][2:0]))phase<=FINISH;
     else begin byte_index<=byte_index+1'b1;delay_left<=8;phase<=DATA_DELAY;end
    end
    FINISH:begin remaining[channel]<=remaining[channel]-1'b1;pending[channel]<=0;phase<=SELECT;end
    default:phase<=FAULT;
   endcase
  end
 end
endmodule
