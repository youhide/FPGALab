// Autonomous offline diagnostic. No external host, cartridge or network.
// Four complete canonical image scans and an input correction/replay.
module snes_timed_diagnostic #(parameter bit BAD_ORACLE=0)(
    input logic clk,reset,
    output logic complete,passed,
    output logic [7:0] stage,
    output logic [31:0] checked_words,master_ticks,
    output logic [31:0] published_frame,
    output logic [127:0] observed_cpu,
    output logic [52:0] observed_time
);
    localparam INIT=0,CMD_REQ=1,CMD_WAIT=2,SCAN_REQ=3,SCAN_WAIT=4,PASS=5,FAIL=6;
    logic [2:0] phase;
    logic [2:0] diag_seq;
    logic cmd_valid,cmd_ready,cmd_done,cmd_rejected,fault,publish;
    logic [1:0] cmd_op;
    logic [6:0] cmd_steps;
    logic [31:0] cmd_target,retained_floor;
    logic [23:0] cmd_context;
    logic [654:0] devices,first_devices;
    logic [127:0] cpu,first_cpu;
    logic [6:0] allocated_pages;
    logic master_tick,backend_wait,boot_ready,rom_valid;
    logic [21:0] rom_address;
    logic [7:0] rom_rdata;
    logic inspect_valid,inspect_ready,inspect_done,inspect_rejected;
    logic [15:0] inspect_address;
    logic [31:0] inspect_data,baseline,expected;
    logic [31:0] slice_start_ticks,first_slice_ticks;
    assign complete=phase==PASS||phase==FAIL;
    assign passed=phase==PASS;
    assign stage={2'b0,diag_seq,phase};
    assign cmd_valid=phase==CMD_REQ;
    assign inspect_valid=phase==SCAN_REQ;
    assign observed_cpu=cpu;
    assign observed_time=devices[654:602];
    snes_diagnostic_rom rom(rom_address,rom_rdata);
    snes_diagnostic_oracle oracle(inspect_address,baseline,diag_seq!=2,diag_seq!=3,expected);
    snes_timed_core core(clk,reset,1'b1,cmd_valid,cmd_op,cmd_steps,cmd_target,cmd_context,
        cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,cpu,devices,allocated_pages,
        master_tick,backend_wait,boot_ready,rom_valid,rom_address,1'b1,rom_rdata,inspect_valid,inspect_address,
        inspect_ready,inspect_done,inspect_rejected,inspect_data);
    always_comb begin
        cmd_op=0;cmd_steps=40;cmd_target=0;cmd_context=24'h800000;
        case(diag_seq)
            0:begin cmd_steps=20;cmd_context=0;end
            1:; // first input
            2:begin cmd_op=1;cmd_target=1;end
            3:cmd_context=0; // corrected input
            4:begin cmd_op=1;cmd_target=1;end
            5:; // original input replay
            6:begin cmd_op=2;cmd_target=2;end
            default:;
        endcase
    end
    task automatic begin_scan;
      begin inspect_address<=0;baseline<=0;phase<=SCAN_REQ;end
    endtask
    always_ff @(posedge clk)begin
        if(reset)begin
            phase<=INIT;diag_seq<=0;checked_words<=0;master_ticks<=0;inspect_address<=0;baseline<=0;
            first_cpu<=0;first_devices<=0;first_slice_ticks<=0;slice_start_ticks<=0;
        end else begin
            if(master_tick)master_ticks<=master_ticks+1'b1;
            if(fault)phase<=FAIL;
            else case(phase)
                INIT:if(cmd_ready)phase<=CMD_REQ;
                CMD_REQ:if(cmd_ready)begin slice_start_ticks<=master_ticks;phase<=CMD_WAIT;end
                CMD_WAIT:if(cmd_done)begin
                    if(cmd_rejected)phase<=FAIL;
                    else case(diag_seq)
                        0:if(published_frame!=1||allocated_pages!=0)phase<=FAIL;
                          else begin diag_seq<=1;phase<=CMD_REQ;end
                        1:if(published_frame!=2||allocated_pages!=3||!cpu[122]||master_ticks-slice_start_ticks!=964)phase<=FAIL;
                          else begin first_cpu<=cpu;first_devices<=devices;first_slice_ticks<=master_ticks-slice_start_ticks;begin_scan();end
                        2:if(published_frame!=1||allocated_pages!=0)phase<=FAIL;else begin_scan();
                        3:if(published_frame!=2||devices[654:602]!=first_devices[654:602]||
                            master_ticks-slice_start_ticks!=first_slice_ticks)phase<=FAIL;else begin_scan();
                        4:if(published_frame!=1||allocated_pages!=0)phase<=FAIL;
                          else begin diag_seq<=5;phase<=CMD_REQ;end
                        5:if(published_frame!=2||cpu!=first_cpu||devices!=first_devices||
                            master_ticks-slice_start_ticks!=first_slice_ticks)phase<=FAIL;else begin_scan();
                        6:if(retained_floor!=2||allocated_pages!=0||checked_words!=197120)phase<=FAIL;else phase<=PASS;
                        default:phase<=FAIL;
                    endcase
                end
                SCAN_REQ:if(inspect_ready)phase<=SCAN_WAIT;
                SCAN_WAIT:if(inspect_done)begin
                    if(inspect_rejected||inspect_data!=(expected^(BAD_ORACLE&&inspect_address==4?32'd1:32'd0)))phase<=FAIL;
                    else begin checked_words<=checked_words+1'b1;
                        if(inspect_address==16'hc07f)begin diag_seq<=diag_seq+1'b1;phase<=CMD_REQ;end
                        else begin inspect_address<=inspect_address+1'b1;baseline<=baseline+32'h9e3779b9;phase<=SCAN_REQ;end
                    end
                end
                PASS:phase<=PASS;
                default:phase<=FAIL;
            endcase
        end
    end
endmodule
