module system_tb;
    logic clk=0;always #5 clk=!clk;
    logic reset=1,step=0,restore_valid=0,vblank=0,hblank=0,dot_tick=0;
    logic [8:0] hcount=0,vcount=0;
    logic [11:0] pad1=0,pad2=0;
    wire idle,done,fault,rejected,restore_accepted;
    wire [127:0] cpu_state;
    wire [144:0] device_state;
    logic [127:0] restore_cpu=0;
    logic [144:0] restore_devices=0;
    wire [1:0] interrupt_accepted;
    wire ram_valid,ram_write,rom_valid,vram_valid,cgram_valid,forced_blank;
    wire [16:0] ram_address;
    wire [7:0] ram_wdata,cgram_address;
    wire [21:0] rom_address;
    wire [14:0] vram_word,cgram_wdata;
    wire [1:0] vram_lanes;
    wire [15:0] vram_wdata;
    wire [3:0] brightness;
    logic ram_ready=1,rom_ready=1,vram_ready=1,cgram_ready=1;
    logic [7:0] ram[0:131071],rom[0:32767];
    logic [15:0] vram[0:32767],saved_vram[0:32767];
    logic [14:0] cgram[0:255],saved_cgram[0:255];
    wire [7:0] ram_rdata=ram[ram_address],rom_rdata=rom[rom_address[14:0]];
    snes_ppu_system dut(.*);
    logic [2:0] px=0,py=0;
    logic hflip=0,vflip=0;
    wire [14:0] tile_word,rgb555;
    wire [7:0] color_address;
    snes_tile2_pixel pixel(15'b0,10'b0,5'b0,px,py,hflip,vflip,forced_blank,
        tile_word,vram[tile_word],color_address,cgram[color_address],rgb555);
    integer cycle=0,steps=0,vwrites=0,cwrites=0,idx=0,i,j,k,col,timeout,fd;
    logic [7:0] plane0,plane1;
    logic [14:0] palette[0:3],expected;
    string capture;
    always @(posedge clk) if(!reset)begin
        cycle<=cycle+1;
        if(rejected||fault)$fatal(1,"system rejected");
        if(ram_valid&&ram_ready&&ram_write)ram[ram_address]<=ram_wdata;
        if(vram_valid&&vram_ready)begin
            if(vram_lanes[0])vram[vram_word][7:0]<=vram_wdata[7:0];
            if(vram_lanes[1])vram[vram_word][15:8]<=vram_wdata[15:8];
            vwrites<=vwrites+1;
        end
        if(cgram_valid&&cgram_ready)begin cgram[cgram_address]<=cgram_wdata;cwrites<=cwrites+1;end
    end
    task tick;begin @(posedge clk);#1;end endtask
    task emit(input [7:0] d);begin rom[idx]=d;idx=idx+1;end endtask
    task put(input [15:0] addr,input [7:0] d);
      begin emit('ha9);emit(d);emit('h8d);emit(addr[7:0]);emit(addr[15:8]);end
    endtask
    task run;
      begin
        while(!cpu_state[122]) begin
            @(negedge clk);step=1;tick();@(negedge clk);step=0;timeout=0;
            while(!done)begin
                rom_ready=(cycle%4)!=1;vram_ready=(cycle%5)!=2;cgram_ready=(cycle%3)!=0;
                tick();@(negedge clk);timeout=timeout+1;if(timeout>100)$fatal(1,"timeout");
            end
            steps=steps+1;if(steps>300)$fatal(1,"missing STP");
        end
        rom_ready=1;vram_ready=1;cgram_ready=1;
      end
    endtask
    logic [127:0] initial_cpu,final_cpu;
    logic [144:0] initial_devices,final_devices;
    initial begin
        for(i=0;i<131072;i=i+1)ram[i]=0;
        for(i=0;i<32768;i=i+1)begin rom[i]='hea;vram[i]=0;end
        for(i=0;i<256;i=i+1)cgram[i]=0;
        palette[0]=15'h0000;palette[1]=15'h001f;palette[2]=15'h03e0;palette[3]=15'h7c00;
        put('h2100,'h80);put('h2115,'h80);put('h2116,0);put('h2117,0);
        for(i=0;i<8;i=i+1)begin
            plane0=0;plane1=0;
            for(j=0;j<8;j=j+1)begin col=(i+j)%4;plane0[7-j]=col[0];plane1[7-j]=col[1];end
            put('h2118,plane0);put('h2119,plane1);
        end
        put('h2121,0);
        for(i=0;i<4;i=i+1)begin put('h2122,palette[i][7:0]);put('h2122,{1'b1,palette[i][14:8]});end
        put('h2100,'h0f);emit('hdb);
        rom['h7ffc]=0;rom['h7ffd]='h80;
        repeat(2)tick();@(negedge clk);reset=0;while(!idle)tick();
        initial_cpu=cpu_state;initial_devices=device_state;run();
        if(forced_blank||brightness!==15)$fatal(1,"enable video");
        final_cpu=cpu_state;final_devices=device_state;
        for(i=0;i<32768;i=i+1)saved_vram[i]=vram[i];
        for(i=0;i<256;i=i+1)saved_cgram[i]=cgram[i];
        // Restore complete initial VRAM/CGRAM and CPU/port checkpoint.
        @(negedge clk);restore_valid=1;restore_cpu=initial_cpu;restore_devices=initial_devices;
        for(i=0;i<32768;i=i+1)vram[i]=0;
        for(i=0;i<256;i=i+1)cgram[i]=0;
        tick();if(!restore_accepted||cpu_state!==initial_cpu||device_state!==initial_devices)$fatal(1,"restore");
        @(negedge clk);restore_valid=0;run();
        if(cpu_state!==final_cpu||device_state!==final_devices)$fatal(1,"replay CPU/device");
        for(i=0;i<32768;i=i+1)if(vram[i]!==saved_vram[i])$fatal(1,"VRAM replay %h",i);
        for(i=0;i<256;i=i+1)if(cgram[i]!==saved_cgram[i])$fatal(1,"CGRAM replay %h",i);
        if($value$plusargs("capture=%s",capture))begin fd=$fopen(capture,"w");if(fd==0)$fatal(1,"capture open");end
        for(k=0;k<4;k=k+1)begin
            hflip=k[0];vflip=k[1];
            for(i=0;i<8;i=i+1)for(j=0;j<8;j=j+1)begin
                px=j;py=i;#1;col=((hflip?7-j:j)+(vflip?7-i:i))%4;
                expected=palette[col];
                if(rgb555!==expected)$fatal(1,"pixel %0d %0d flip %0d",j,i,k);
                if(fd)$fdisplay(fd,"%04h",rgb555);
            end
        end
        if(fd)$fclose(fd);
        $display("CPU steps=%0d VRAM byte writes=%0d CGRAM word writes=%0d pixels=256 all VRAM/CGRAM replayed",steps,vwrites,cwrites);
        $finish;
    end
endmodule
