module brr_tb;
 logic signed [3:0] nibble;logic [3:0] range_code;logic [1:0] filter;logic signed [14:0] old_sample,older_sample;
 wire signed [14:0] decoded;wire signed [15:0] pcm;
 snes_brr_sample dut(.*);
 logic [14:0] want;integer fd,n,checks=0;string path;
 initial begin
  if(!$value$plusargs("vectors=%s",path))$fatal(1,"vector path");fd=$fopen(path,"r");
  while(!$feof(fd))begin
   n=$fscanf(fd,"%h %h %h %h %h %h\n",nibble,range_code,filter,old_sample,older_sample,want);
   if(n!=6)$fatal(1,"malformed vector");#1;
   if(decoded!==want||pcm!=={want,1'b0})$fatal(1,"BRR n%h r%h f%h old%h older%h got%h want%h",nibble,range_code,filter,old_sample,older_sample,decoded,want);
   checks++;
  end
  if(checks!=131072)$fatal(1,"coverage %d",checks);$fclose(fd);$display("BRR arithmetic %d exact cases",checks);$finish;
 end
endmodule
