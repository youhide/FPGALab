`timescale 1ns/1ps
// Raw 16-bit word exchanges. No GP kind encoding in this SV host harness.
module word_bridge;
    reg clk=0,reset=1,io_enable=0,fp_enable=0,io_strobe=0;
    reg [15:0] host_word=0,incoming;
    wire [45:0] hps_bus;
    assign hps_bus[31:16]=host_word;
    assign hps_bus[35:33]={fp_enable,io_enable,io_strobe};
    wire [7:0] r,g,b;
    wire [15:0] al,ar;
    emu dut(.CLK_50M(clk),.RESET(reset),.HPS_BUS(hps_bus),.VGA_R(r),.VGA_G(g),.VGA_B(b),.AUDIO_L(al),.AUDIO_R(ar));
    always #5 clk=~clk;
    integer rc,n,i,sessions=0,reads=0,writes=0;
    reg [63:0] command;
    reg [15:0] replies[0:2];
    localparam STDIN=32'h80000000;
    always @(posedge clk)if(!dut.core_reset&&dut.bus_valid&&dut.bus_ready)begin if(dut.bus_write)writes=writes+1;else reads=reads+1;end
    task automatic word(input[15:0] data,output[15:0] reply);
        begin @(negedge clk);host_word=data;io_strobe=1;@(negedge clk);io_strobe=0;reply=hps_bus[15:0];end
    endtask
    initial begin
        repeat(4)@(negedge clk);
`ifdef ACTUAL_HPS
        io_enable=1;word(16'h0001,incoming);word(0,incoming);@(negedge clk);io_enable=0;repeat(2)@(negedge clk);
        io_enable=1;word(16'h001e,incoming);for(i=0;i<8;i=i+1)word(0,incoming);@(negedge clk);io_enable=0;repeat(2)@(negedge clk);
`endif
        reset=0;repeat(4500)@(negedge clk);$display("READY");$fflush();
        forever begin
            rc=$fscanf(STDIN,"%s",command);if(rc!=1)$fatal(1,"EOF");
            case(command)
                "X":begin
                    rc=$fscanf(STDIN,"%d",n);if(rc!=1||n<2||n>3)$fatal(1,"word count");
                    @(negedge clk);io_enable=1;
                    for(i=0;i<n;i=i+1)begin rc=$fscanf(STDIN,"%h",incoming);if(rc!=1)$fatal(1,"word");
                        word(incoming,replies[i]);end
                    @(negedge clk);io_enable=0;repeat(2)@(negedge clk);sessions=sessions+1;
                    $write("OK");for(i=0;i<n;i=i+1)$write(" %04h",replies[i]);$display("");$fflush();
                end
                "I":begin
                    rc=$fscanf(STDIN,"%d",n);
                    if(rc!=1||n<1||n>100000)$fatal(1,"invalid idle interval");
                    repeat(n)@(negedge clk);$display("OK");$fflush();
                end
                "Q":begin $display("BYE %0d %0d %0d",sessions,reads,writes);$fflush();$finish;end
                default:$fatal(1,"unknown transaction");
            endcase
        end
    end
    initial begin #1000000000;$fatal(1,"timeout");end
endmodule
