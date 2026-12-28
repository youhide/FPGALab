module math_tb;
    logic clk=0,reset=1,master_tick=0,valid=0,write=1,restore_valid=0;always #5 clk=!clk;
    logic [23:0] address=0;
    logic [7:0] wdata=0;
    logic [111:0] restore_state=0;
    wire selected,ready,rejected,busy,restore_accepted;
    wire [7:0] rdata;
    wire [111:0] checkpoint;
    snes_cpu_math dut(.*);
    integer i,j,a,want_q,want_r,muls=0,divs=0;
    logic [15:0] got_q,got_r;
    logic [7:0] lo,hi;
    logic [111:0] mid;
    task tick;begin @(posedge clk);#1;end endtask
    task put(input [15:0] a,input [7:0] v);
      begin @(negedge clk);valid=1;address={8'h80,a};wdata=v;write=1;#1;
        if(!selected||!ready||rejected)$fatal(1,"math write");tick();@(negedge clk);valid=0;end
    endtask
    task get(input [15:0] a,output [7:0] v);
      begin @(negedge clk);valid=1;address={8'h00,a};write=0;#1;
        if(!selected||!ready||rejected)$fatal(1,"math read");v=rdata;tick();@(negedge clk);valid=0;end
    endtask
    task wait_ticks(input integer n);
      begin @(negedge clk);master_tick=1;repeat(n)tick();@(negedge clk);master_tick=0;end
    endtask
    initial begin
        repeat(2)tick();@(negedge clk);reset=0;
        put('h4202,'hff);put('h4203,'hff);wait_ticks(17);mid=checkpoint;
        @(negedge clk);valid=1;write=0;address='h004216;#1;if(!rejected||ready)$fatal(1,"early read accepted");
        tick();if(checkpoint!==mid)$fatal(1,"refused read changed state");@(negedge clk);valid=0;
        wait_ticks(30);if(!busy)$fatal(1,"early done");wait_ticks(1);if(busy)$fatal(1,"late done");
        get('h4216,lo);get('h4217,hi);if({hi,lo}!==16'hfe01)$fatal(1,"mul result");
        @(negedge clk);restore_valid=1;restore_state=mid;#1;if(!restore_accepted)$fatal(1,"restore refused");
        tick();@(negedge clk);restore_valid=0;wait_ticks(31);get('h4216,lo);get('h4217,hi);
        if({hi,lo}!==16'hfe01)$fatal(1,"mid restore failed");
        for(i=0;i<256;i=i+1)for(j=0;j<256;j=j+1)begin
            put('h4202,i);put('h4203,j);wait_ticks(48);
            if(busy)$fatal(1,"multiply deadline");get('h4216,lo);get('h4217,hi);
            if({hi,lo}!==16'(i*j))$fatal(1,"mul %d %d",i,j);muls=muls+1;
        end
        for(i=0;i<256;i=i+1)for(j=0;j<128;j=j+1)begin
            a=j==0?0:j==1?65535:(j*509+i*271)%65536;
            put('h4204,a[7:0]);put('h4205,a[15:8]);put('h4206,i);wait_ticks(96);
            if(busy)$fatal(1,"division deadline");
            get('h4214,lo);get('h4215,hi);got_q={hi,lo};get('h4216,lo);get('h4217,hi);got_r={hi,lo};
            want_q=i==0?65535:a/i;want_r=i==0?a:a%i;
            if(got_q!==want_q[15:0]||got_r!==want_r[15:0])$fatal(1,"division %d %d got %h %h expected %h %h",a,i,got_q,got_r,want_q,want_r);
            divs=divs+1;
        end
        $display("unsigned products=%0d divisions=%0d with 48/96 virtual ticks, busy refusal and restored operation",muls,divs);$finish;
    end
endmodule
