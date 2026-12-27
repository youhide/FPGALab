// Offline target primitive probe. Do not load an unqualified generated file.
module hps_gp_probe(input wire clock,reset_n,output wire led);
    wire [31:0] gp_out,gp_in;
    cyclonev_hps_interface_mpu_general_purpose port(.gp_in(gp_in),.gp_out(gp_out));
    gp_echo echo(clock,!reset_n,gp_out,gp_in);
    assign led=gp_in[31];
endmodule
