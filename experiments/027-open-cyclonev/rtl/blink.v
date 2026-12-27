module blink(input wire clock, output wire led);
    reg [15:0] count = 0;
    always @(posedge clock) count <= count + 1'b1;
    assign led = count[15];
endmodule
