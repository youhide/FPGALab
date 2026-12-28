module time_tb;
    logic clk=0;always #5 clk=!clk;
    logic reset=1,master_ce=0,restore_valid=0;
    logic [52:0] restore_state=0;
    wire [8:0] hcount,vcount;
    wire [2:0] subdot;
    wire [31:0] frame_number;
    wire hblank,vblank,dot_tick,restore_accepted;
    wire [52:0] checkpoint;
    snes_ntsc_time dut(.*);
    wire vh_overscan;
    snes_ntsc_time #(.OVERSCAN(1)) overscan(clk,reset,master_ce,,,,,,vh_overscan,,restore_valid,restore_state,,);
    logic [23:0] address=0;
    logic fastrom=0;
    wire [3:0] clocks;
    snes_access_speed speed(.*);
    integer b,o,mode,expected,scan=0,normal=0,shorts=0,total=0,dots=0;
    integer counts[0:2];
    integer f,v,h,s,last;
    logic [52:0] saved;
    task tick;begin @(posedge clk);#1;end endtask
    initial begin
        // One representative for every 256-byte page across entire CPU map;
        // transitions occur only at page boundaries in the measured table.
        for(mode=0;mode<2;mode=mode+1)begin
            fastrom=mode;for(b=0;b<256;b=b+1)for(o=0;o<65536;o=o+256)begin
                address=b*65536+o;
                expected=8;
                if(b<64||(b>=128&&b<192))begin
                    if(o>=8192&&o<24576)expected=(o>=16384&&o<16896)?12:6;
                    if(b>=128&&o>=32768&&mode)expected=6;
                end else if(b>=192&&mode)expected=6;
                #1;if(clocks!==expected)$fatal(1,"speed %h %0d",address,mode);
                // Last byte of same measured region.
                address=b*65536+o+255;#1;if(clocks!==expected)$fatal(1,"page end speed");
                scan=scan+2;
            end
        end
        @(negedge clk);reset=0;master_ce=1;
        // Independent nested geometry model compares every master tick of
        // normal + short-field NTSC frames, and two VBlank configurations.
        for(f=0;f<2;f=f+1)for(v=0;v<262;v=v+1)for(h=0;h<340;h=h+1)begin
            last=(f==1&&v==240)?3:(h==323||h==327)?5:3;
            for(s=0;s<=last;s=s+1)begin
                #1;if(frame_number!==f||hcount!==h||vcount!==v||subdot!==s||hblank!==(h>=274||h==0)||
                    vblank!==(v>=225)||vh_overscan!==(v>=240)||dot_tick!==(s==0))$fatal(1,"geometry %d %d %d %d",f,v,h,s);
                if(dot_tick)dots=dots+1;
                tick();total=total+1;if(f==0)normal=normal+1;else shorts=shorts+1;
                @(negedge clk);
            end
        end
        if(frame_number!==2||hcount!==0||vcount!==0||subdot!==0)$fatal(1,"frame wrap");
        // Restore one long dot and reject noncanonical short-dot state.
        master_ce=0;restore_valid=1;restore_state={32'd0,9'd323,9'd10,3'd4};#1;
        if(!restore_accepted)$fatal(1,"long-dot restore");
        tick();saved=checkpoint;
        @(negedge clk);restore_state={32'd1,9'd323,9'd240,3'd4};#1;
        if(restore_accepted)$fatal(1,"short-dot invalid restore");
        tick();if(checkpoint!==saved)$fatal(1,"rejected restore mutated");
        $display("timing page boundary checks=%0d master cycles=%0d normal=%0d short=%0d dots=%0d",scan,total,normal,shorts,dots);
        $finish;
    end
endmodule
