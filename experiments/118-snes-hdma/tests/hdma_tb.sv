module hdma_tb;
 logic clk=0,reset=1,mm_valid=0,mm_write=1;always #5 clk=!clk;
 logic [23:0] mm_address=0;logic [7:0] mm_wdata=0;logic [455:0] dma_config=0;
 logic field_init=0,line_event=0,bus_idle=0,vblank=1,ready_override=0,bus_rejected=0,restore_valid=0;
 logic [415:0] restore_state=0;
 wire mm_selected,mm_ready,mm_rejected,block_cpu,bus_owner,fault,master_tick,bus_valid,bus_write,restore_accepted;
 wire [7:0] mm_rdata,enabled,bus_wdata;wire [23:0] bus_address;wire [415:0] checkpoint;
 logic [7:0] memory[0:65535];wire bus_ready=bus_valid&&ready_override;wire [7:0] bus_rdata=memory[bus_address[15:0]];
 snes_hdma_channel dut(.*);
 integer writes=0,expected_ch=0,expected_byte=0,reads=0,checks=0;logic [415:0] mid,final_state;logic [23:0] stalled_address;
 function automatic integer bytes_for(input integer mode);
  case(mode)0:bytes_for=1;1,2,6:bytes_for=2;default:bytes_for=4;endcase
 endfunction
 function automatic integer offset(input integer mode,input integer n);
  case(mode)0,2,6:offset=0;1,5:offset=n%2;3,7:offset=n/2;4:offset=n;default:offset=0;endcase
 endfunction
 always @(posedge clk)if(!reset&&bus_valid&&bus_ready)begin
  if(bus_write)begin
   if(bus_address!==24'('h210d+offset(expected_ch,expected_byte))||bus_wdata!==8'(expected_ch*16+expected_byte))$fatal(1,"channel %d byte %d got %h=%h",expected_ch,expected_byte,bus_address,bus_wdata);
   writes<=writes+1;
   if(expected_byte+1==bytes_for(expected_ch))begin expected_ch<=expected_ch+1;expected_byte<=0;end
   else expected_byte<=expected_byte+1;
  end else reads<=reads+1;
 end
 task tick;begin @(posedge clk);#1;end endtask
 task enable(input [7:0] mask,input logic accept);
 begin @(negedge clk);mm_valid=1;mm_write=1;mm_address='h00420c;mm_wdata=mask;#1;
  if(!mm_selected||mm_ready!==accept||mm_rejected===accept)$fatal(1,"enable admission");
  tick();@(negedge clk);mm_valid=0;end endtask
 task pulse_line;begin @(negedge clk);line_event=1;tick();@(negedge clk);line_event=0;end endtask
 task drain;begin while(block_cpu)begin tick();if(fault)$fatal(1,"HDMA fault");end end endtask
 initial begin
  for(integer i=0;i<8;i++)begin
   dma_config[i*56+16+:40]={8'(i|(i%2?64:0)),8'h0d,8'b0,16'('h8000+32*i)};
   memory['h8000+32*i]=1;
   if(i%2)begin memory['h8001+32*i]=8'(32*i);memory['h8002+32*i]='h90;memory['h8003+32*i]=0;memory['h8004+32*i]='h55;memory['h8005+32*i]='haa;end
   else memory['h8001+32*i+bytes_for(i)]=0;
   for(integer j=0;j<bytes_for(i);j++)memory[(i%2?'h9000:'h8001)+32*i+j]=8'(i*16+j);
  end
  repeat(2)tick();@(negedge clk);reset=0;vblank=0;enable('hff,0);vblank=1;enable('hff,1);
  @(negedge clk);vblank=0;field_init=1;tick();@(negedge clk);field_init=0;vblank=0;
  pulse_line();repeat(7)begin tick();if(bus_owner||bus_valid||!block_cpu)$fatal(1,"HDMA seized active CPU bus");end
  @(negedge clk);bus_idle=1;while(!bus_valid)tick();
  mid=checkpoint;stalled_address=bus_address;
  repeat(17)begin tick();if(!bus_valid||bus_address!==stalled_address||checkpoint!==mid)$fatal(1,"backend stall changed request");end
  @(negedge clk);ready_override=1;drain();
  if(writes!=23||expected_ch!=8)$fatal(1,"channel/pattern coverage %d",writes);
  mid=checkpoint;pulse_line();drain();final_state=checkpoint;
  if(checkpoint[399:392]!=0)$fatal(1,"terminators not cleared");
  for(integer i=0;i<8;i++)begin
    if(checkpoint[i*49+:16]!==(16'('h8000+32*i+(i%2?(i==7?5:6):2+bytes_for(i)))))$fatal(1,"terminator pointer %d got %h",i,checkpoint[i*49+:16]);
    checks++;
  end
  @(negedge clk);restore_valid=1;restore_state=mid;#1;if(!restore_accepted)$fatal(1,"restore rejected");tick();@(negedge clk);restore_valid=0;
  pulse_line();drain();if(checkpoint!==final_state||writes!=23)$fatal(1,"terminate replay");
  $display("HDMA 8 channel order and all 8 patterns: %d writes, %d table/data reads incl replay, %d termination pointer checks, 7-cycle ownership wait, 17-cycle backend stall",writes,reads,checks);$finish;
 end
endmodule
