module brr_stream_tb;
 logic clk=0,reset=1,start=0;always #5 clk=!clk;
 logic [7:0] dir_page=1,srcn=3;logic [15:0] max_samples=32;
 wire busy,done,rejected,truncated,end_seen,sample_valid;wire signed [15:0] pcm;wire [15:0] read_address;
 logic [7:0] mem[0:65535];wire [7:0] read_data=mem[read_address];
 snes_brr_snapshot dut(.*);integer samples=0;
 always @(posedge clk)if(sample_valid)begin if(pcm!==(samples%2? -16'sd8:16'sd6))$fatal(1,"BRR loop sample %d %h",samples,pcm);samples<=samples+1;end
 task tick;begin @(posedge clk);#1;end endtask
 task run(input [15:0] limit);begin @(negedge clk);samples=0;max_samples=limit;start=1;tick();@(negedge clk);start=0;while(!done)tick();end endtask
 initial begin
  mem['h10c]='hfc;mem['h10d]='hff;mem['h10e]='hfc;mem['h10f]='hff;
  mem['hfffc]=3;for(integer i=1;i<9;i++)mem[16'('hfffc+i)]='h78;
  repeat(2)tick();@(negedge clk);reset=0;run(32);
  if(samples!=32||!end_seen||!truncated||rejected)$fatal(1,"loop/cap");
  @(negedge clk);mem['hfffc]=1;run(64);if(samples!=16||!end_seen||truncated||rejected)$fatal(1,"end flag");
  @(negedge clk);max_samples=0;start=1;tick();if(!done||!rejected||busy)$fatal(1,"zero cap rejected");$display("BRR stream: directory indexing, 16-bit wrap, end-loop and cap, end-mute and zero-cap refusal verified");$finish;
 end
endmodule
