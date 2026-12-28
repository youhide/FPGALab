module game_tb;
    logic clk=0,system_reset=1;always #5 clk=!clk;
    logic cmd_valid=0;
    logic [1:0] cmd_op=0;
    logic [8:0] cmd_steps=0;
    logic [31:0] cmd_target=0;
    logic [23:0] cmd_context=0;
    wire cmd_ready,cmd_done,cmd_rejected,publish,fault,master_tick,backend_wait,boot_ready,rom_valid;
    wire [31:0] published_frame,retained_floor,raster_field;
    wire [127:0] published_cpu;
    wire [706:0] published_devices;
    wire [6:0] allocated_pages;
    wire [8:0] hcount,vcount;
    wire force_blank,bg_enabled;
    wire [14:0] bg_map_base,bg_tile_base;
    wire [9:0] bg_scroll_x,bg_scroll_y;
    wire [21:0] rom_address;
    logic [7:0] rom[0:32767];
    wire [7:0] rom_rdata=rom[rom_address[14:0]];
    logic peek_valid=0,render_start=0;
    logic [15:0] peek_address=0;
    wire render_ready,render_done,render_rejected,render_publish,render_read,front_valid;
    wire [15:0] render_address;
    wire [31:0] front_frame;
    logic [13:0] front_index=0;
    wire [14:0] front_rgb;
    wire inspect_ready,inspect_done,inspect_rejected;
    wire [31:0] inspect_data;
    snes_bg1_field_core core(clk,system_reset,1'b1,cmd_valid&&render_ready,cmd_op,cmd_steps,cmd_target,cmd_context,
        cmd_ready,cmd_done,cmd_rejected,publish,fault,published_frame,retained_floor,published_cpu,published_devices,
        allocated_pages,master_tick,backend_wait,boot_ready,raster_field,hcount,vcount,force_blank,bg_map_base,bg_tile_base,bg_scroll_x,bg_scroll_y,bg_enabled,
        rom_valid,rom_address,1'b1,rom_rdata,peek_valid||render_read,peek_valid?peek_address:render_address,
        inspect_ready,inspect_done,inspect_rejected,inspect_data);
    wire source_idle=!render_ready||(cmd_ready&&!cmd_valid&&!peek_valid);
    snes_bg1_tiles render(clk,system_reset,render_start,source_idle,published_frame,retained_floor,force_blank,bg_enabled,bg_map_base,bg_tile_base,bg_scroll_x,bg_scroll_y,
        render_ready,render_done,render_rejected,render_publish,render_read,render_address,
        inspect_ready,inspect_done,inspect_rejected,inspect_data,front_valid,front_frame,front_index,front_rgb);
    integer cycles=0,ticks=0,idle_ticks=0,fields=0,readops=0,init_slices=0,waits,i,fd,inputs,move_no=0;
    string romfile,capture_dir,inputfile;
    always @(posedge clk)if(!system_reset)begin
        cycles<=cycles+1;
        if(master_tick)ticks<=ticks+1;
        if(core.core.idle_master_tick)idle_ticks<=idle_ticks+1;
        if(render_read&&inspect_ready)readops<=readops+1;
        if(fault)$fatal(1,"game fault CPU=%h PC=%h field=%0d",core.cpu_state,core.core.cpu_address,raster_field);
    end
    task tick;begin @(posedge clk);#1;end endtask
    task command(input [1:0] op,input [8:0] budget,input [31:0] target,input [11:0] pad);
      begin
        @(negedge clk);if(!cmd_ready||!render_ready)$fatal(1,"command not ready");
        cmd_op=op;cmd_steps=budget;cmd_target=target;cmd_context={pad,12'b0};cmd_valid=1;
        tick();@(negedge clk);cmd_valid=0;waits=0;
        while(!cmd_done)begin tick();waits=waits+1;if(waits>1500000)$fatal(1,"timeout op %d CPU=%h H=%d V=%d field=%d phase=%d",op,core.cpu_state,hcount,vcount,raster_field,core.ctl.phase);end
        if(cmd_rejected)$fatal(1,"rejected op=%d budget=%d CPU=%h frame=%0d raster=%0d",op,budget,published_cpu,published_frame,raster_field);
      end
    endtask
    task confirm;begin command(2,0,published_frame,0);end endtask
    task field(input [11:0] pad);
      logic [31:0] target;
      begin
        target=raster_field+(vcount>=225?1:0);
        command(3,256,0,pad);
        if(!published_cpu[121]||raster_field!==target||vcount<225)$fatal(1,"field boundary not WAI/VBlank");
        fields=fields+1;
      end
    endtask
    task peek(input [15:0] addr,output [31:0] wordvalue);
      begin @(negedge clk);if(!inspect_ready||!render_ready)$fatal(1,"peek not ready");
        peek_valid=1;peek_address=addr;tick();@(negedge clk);peek_valid=0;
        waits=0;while(!inspect_done)begin tick();waits=waits+1;if(waits>1000)$fatal(1,"peek timeout");end
        if(inspect_rejected)$fatal(1,"peek refused");wordvalue=inspect_data;
      end
    endtask
    logic [31:0] position,scoreword;
    task state(input integer x,y,gx,gy,score);
      begin peek(8,position);peek(9,scoreword);
        if(position!=={8'(gy),8'(gx),8'(y),8'(x)}||scoreword[7:0]!==score[7:0])
            $fatal(1,"game state got %h score=%h want %d,%d,%d,%d score=%d",position,scoreword[7:0],x,y,gx,gy,score);
      end
    endtask
    task capture(input string name,input bit expected_refusal);
      logic prior_valid;logic [31:0] prior_frame;
      begin @(negedge clk);if(!render_ready||!cmd_ready)$fatal(1,"render not idle");
        prior_valid=front_valid;prior_frame=front_frame;render_start=1;tick();@(negedge clk);render_start=0;
        waits=0;while(!render_done)begin
            if(front_valid!==prior_valid||front_frame!==prior_frame)$fatal(1,"partial frame");
            tick();waits=waits+1;if(waits>200000)$fatal(1,"render timeout");
        end
        if(render_rejected!==expected_refusal)$fatal(1,"render result %s",name);
        if(expected_refusal)begin
            if(front_valid!==prior_valid||front_frame!==prior_frame)$fatal(1,"speculative frame leaked");
        end else begin
            if(!front_valid||front_frame!==published_frame)$fatal(1,"invalid front");
            fd=$fopen({capture_dir,"/",name,".hex"},"w");if(!fd)$fatal(1,"capture open");
            for(i=0;i<16384;i=i+1)begin front_index=i[13:0];#1;$fdisplay(fd,"%04h",front_rgb);end
            $fclose(fd);
            $display("CAPTURE %s slice=%0d raster=%0d H=%0d V=%0d",name,published_frame,raster_field,hcount,vcount);
            $fflush();
        end
      end
    endtask
    integer padvalue;
    logic [31:0] rewind_frame;
    logic [706:0] rewind_devices;
    initial begin
        if(!$value$plusargs("rom=%s",romfile))$fatal(1,"rom path required");
        if(!$value$plusargs("capture_dir=%s",capture_dir))$fatal(1,"capture output directory required");
        $readmemh(romfile,rom);
        repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
        while(!published_cpu[121])begin
            command(0,64,0,0);confirm();init_slices=init_slices+1;
            if(init_slices>16)$fatal(1,"boot WAI absent");
        end
        if(force_blank||!bg_enabled||bg_map_base!==15'h0400||bg_tile_base!==0||bg_scroll_x!==0||bg_scroll_y!==10'h3ff)$fatal(1,"boot BG registers");
        state(2,2,4,3,0);capture("initial",0);
        if($value$plusargs("inputs=%s",inputfile))begin
            inputs=$fopen(inputfile,"r");if(!inputs)$fatal(1,"input file");
            while($fscanf(inputs,"%d",padvalue)==1)begin
                if(padvalue<0||padvalue>4095)$fatal(1,"bad pad");
                field(padvalue[11:0]);confirm();move_no=move_no+1;
                peek(8,position);peek(9,scoreword);
                $display("MOVE %0d x=%0d y=%0d gem=%0d,%0d score=%0d",move_no,position[7:0],position[15:8],position[23:16],position[31:24],scoreword[7:0]);
                $fflush();
                capture($sformatf("move-%03d",move_no),0);
            end
            $fclose(inputs);
        end else begin
            // Right, speculative down, rewind, corrected right then down.
            field(12'h010);state(3,2,4,3,0);
            rewind_frame=published_frame;rewind_devices=published_devices;
            field(12'h040);state(3,3,4,3,0);capture("speculative",1);
            command(1,0,rewind_frame,0);
            if(published_devices!==rewind_devices)$fatal(1,"field time/device rewind mismatch");
            state(3,2,4,3,0);
            field(12'h010);state(4,2,4,3,0);
            field(12'h040);state(4,3,12,12,1);confirm();capture("collected",0);
            field(12'h020);state(3,3,12,12,1);confirm();capture("moved",0);
        end
        $display("GAME PASS init_slices=%0d executed_fields=%0d master_ticks=%0d idle_ticks=%0d render_reads=%0d fabric_cycles=%0d",init_slices,fields,ticks,idle_ticks,readops,cycles);
        $finish;
    end
endmodule
