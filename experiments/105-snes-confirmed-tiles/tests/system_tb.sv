module system_tb;
    logic clk=0;always #5 clk=!clk;
    logic system_reset=1;wire step,restore_valid,vblank,hblank,dot_tick;
    wire [8:0] hcount,vcount;
    wire [11:0] pad1,pad2;
    wire idle,done,fault,rejected,restore_accepted,boot_ready;
    wire reset=system_reset||!boot_ready;
    wire [127:0] cpu_state;
    wire [144:0] device_state;
    wire [127:0] restore_cpu;
    wire [144:0] restore_devices;
    wire [1:0] interrupt_accepted;
    wire ram_valid,ram_write,rom_valid,vram_valid,cgram_valid,forced_blank;
    wire [16:0] ram_address;
    wire [7:0] ram_wdata,cgram_address,ram_rdata;
    wire [21:0] rom_address;
    wire [14:0] vram_word,cgram_wdata;
    wire [1:0] vram_lanes;
    wire [15:0] vram_wdata;
    wire [3:0] brightness;
    wire ram_ready,vram_ready,cgram_ready;
    logic rom_ready=1;
    logic [7:0] rom[0:32767];
    wire [7:0] rom_rdata=rom[rom_address[14:0]];
    snes_ppu_system dut(.*);
    wire guest_valid,guest_write,guest_conflict,guest_ready,owner_fault;
    wire [15:0] guest_address;
    wire [3:0] guest_mask;
    wire [31:0] guest_data,guest_rdata;
    snes_memory_map mapper(ram_valid,ram_write,ram_address,ram_wdata,vram_valid,vram_word,vram_lanes,vram_wdata,
        cgram_valid,cgram_address,cgram_wdata,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,ram_ready,vram_ready,cgram_ready,ram_rdata);
    wire host_valid;logic peek_valid=0;
    wire [2:0] host_op;
    wire [31:0] host_target;
    wire [15:0] host_address;
    wire host_ready,host_done,host_rejected,frame_open;
    wire [31:0] host_data,frame,retained_floor;
    wire [5:0] allocated_pages;
    snes_memory_owner #(.POOL_BITS(5)) owner(clk,system_reset,boot_ready,guest_valid,guest_write,guest_conflict,guest_address,
        guest_mask,guest_data,guest_ready,guest_rdata,owner_fault,host_valid,host_op,host_target,
        host_address,host_ready,host_done,host_rejected,host_data,frame_open,frame,retained_floor,allocated_pages);
    logic cmd_valid=0,cmd_dot=0;
    logic [1:0] cmd_op=0;
    logic [6:0] cmd_steps=0;
    logic [31:0] cmd_target=0;
    logic [43:0] cmd_context=0;
    wire cmd_ready,cmd_done,cmd_rejected,controller_fault,publish;
    wire [31:0] published_frame;
    wire [127:0] published_cpu;
    wire [144:0] published_devices;
    wire [43:0] context_state;
    wire ctl_mem_valid;
    wire [2:0] ctl_mem_op;
    wire [31:0] ctl_mem_target;
    assign {pad1,pad2,hcount,vcount,hblank,vblank}=context_state;
    assign host_valid=render_read||ctl_mem_valid;
    assign host_op=render_read?3'd6:ctl_mem_op;
    assign host_target=ctl_mem_target;
    snes_slice_controller #(.POOL_BITS(5)) ctl(clk,reset,cmd_valid&&render_ready,cmd_op,cmd_steps,cmd_target,cmd_context,cmd_dot,
        cmd_ready,cmd_done,cmd_rejected,controller_fault,publish,published_frame,published_cpu,published_devices,
        step,restore_valid,restore_cpu,restore_devices,idle,done,fault,rejected,restore_accepted,cpu_state,device_state,
        context_state,dot_tick,ctl_mem_valid,ctl_mem_op,ctl_mem_target,host_ready,host_done,host_rejected,owner_fault,
        frame,retained_floor,allocated_pages);
    logic render_start=0,source_lock=1;
    wire render_ready,render_done,render_rejected,render_publish,render_read,front_valid;
    wire [31:0] front_frame;
    logic [9:0] front_index=0;
    wire [14:0] front_rgb;
    wire source_idle=source_lock&&(!render_ready||(cmd_ready&&!cmd_valid));
    snes_confirmed_tiles renderer(clk,reset,render_start,source_idle,published_frame,retained_floor,
        15'h0400,15'h0000,forced_blank,render_ready,render_done,render_rejected,render_publish,
        render_read,host_address,host_ready,host_done,host_rejected,host_data,front_valid,front_frame,front_index,front_rgb);
    integer i,j,t,col,idx=0,waits,steps=0,render_reads=0,render_publications=0,pixels=0,fd=0;
    logic [15:0] word_value,plane_word;
    logic [14:0] palette[0:3],expected;
    string capture;
    always @(posedge clk)if(!reset)begin
        if(controller_fault||owner_fault||fault||rejected||guest_conflict)$fatal(1,"unexpected fault");
        if(done)steps<=steps+1;
        if(render_read&&host_ready)render_reads<=render_reads+1;
        if(render_publish)render_publications<=render_publications+1;
        if(render_read&&ctl_mem_valid)$fatal(1,"render/admin conflict");
    end
    task tick;begin @(posedge clk);#1;end endtask
    task emit(input [7:0] d);begin rom[idx]=d;idx=idx+1;end endtask
    task put(input [15:0] a,input [7:0] d);begin emit('ha9);emit(d);emit('h8d);emit(a[7:0]);emit(a[15:8]);end endtask
    task putword(input [15:0] v);begin put('h2118,v[7:0]);put('h2119,v[15:8]);end endtask
    task command(input [1:0] op,input [6:0] budget,input [31:0] target);
      begin @(negedge clk);if(!cmd_ready||!render_ready)$fatal(1,"command not ready");
        cmd_valid=1;cmd_op=op;cmd_steps=budget;cmd_target=target;tick();@(negedge clk);cmd_valid=0;
        waits=0;while(!cmd_done)begin tick();waits=waits+1;if(waits>100000)$fatal(1,"command timeout");end
        if(cmd_rejected)$fatal(1,"command rejected");
      end
    endtask
    function automatic integer pattern(input integer tile,input integer x,input integer y);
        if(tile==0)pattern=(x+y)%4;
        else if(x==0||x==7||y==0||y==7)pattern=1;
        else if(x==y||x+y==7)pattern=2;else pattern=3;
    endfunction
    task render(input bit expected_refusal,input bit cancel);
      logic prior_valid;logic [31:0] prior_frame;
      begin
        @(negedge clk);if(!render_ready||!cmd_ready)$fatal(1,"render not idle");
        prior_valid=front_valid;prior_frame=front_frame;render_start=1;tick();@(negedge clk);render_start=0;
        waits=0;while(!render_done)begin
            if(front_valid!==prior_valid||front_frame!==prior_frame)$fatal(1,"partial publication");
            if(cancel&&waits==500)source_lock=0;
            tick();waits=waits+1;if(waits>100000)$fatal(1,"render timeout");
        end
        if(render_rejected!==expected_refusal)$fatal(1,"render result");
        if(expected_refusal&&(front_valid!==prior_valid||front_frame!==prior_frame))$fatal(1,"aborted publication");
        source_lock=1;
      end
    endtask
    task compare_pixels(input bit do_capture);
      integer x,y,tx,ty,tile,sx,sy;
      begin
        for(i=0;i<1024;i=i+1)begin
            front_index=i[9:0];#1;
            x=i%32;y=i/32;tx=x/8;ty=y/8;tile=(tx+ty)%2;
            sx=tx%2?7-(x%8):x%8;sy=ty%2?7-(y%8):y%8;
            col=pattern(tile,sx,sy);expected=palette[col];
            if(front_rgb!==expected)$fatal(1,"pixel %0d got %h expected %h",i,front_rgb,expected);
            if(do_capture&&fd)$fdisplay(fd,"%04h",front_rgb);
            pixels=pixels+1;
        end
      end
    endtask
    initial begin
        for(i=0;i<32768;i=i+1)rom[i]='hea;
        palette[0]='h0421;palette[1]='h001f;palette[2]='h03e0;palette[3]='h7c00;
        put('h2100,'h80);put('h2115,'h80);put('h2116,0);put('h2117,0);
        for(t=0;t<2;t=t+1)for(i=0;i<8;i=i+1)begin
            plane_word=0;
            for(j=0;j<8;j=j+1)begin col=pattern(t,j,i);plane_word[7-j]=col[0];plane_word[15-j]=col[1];end
            putword(plane_word);
        end
        put('h2116,0);put('h2117,4);
        for(i=0;i<4;i=i+1)for(j=0;j<4;j=j+1)begin
            word_value=(i+j)%2;
            word_value[14]=j%2;word_value[15]=i%2;putword(word_value);
        end
        put('h2121,0);
        for(i=0;i<4;i=i+1)begin put('h2122,palette[i][7:0]);put('h2122,{1'b0,palette[i][14:8]});end
        put('h2100,'h0f);emit('hdb);
        rom['h7ffc]=0;rom['h7ffd]='h80;
        repeat(3)tick();@(negedge clk);system_reset=0;while(!cmd_ready)tick();
        command(0,64,0);render(1,0);if(front_valid)$fatal(1,"speculative image leaked");
        command(0,64,0);command(0,64,0);
        if(!cpu_state[122]||forced_blank)$fatal(1,"program not stopped/visible");
        command(2,0,published_frame);
        render(0,0);if(!front_valid||front_frame!==published_frame)$fatal(1,"confirmed image missing");
        if($value$plusargs("capture=%s",capture))begin fd=$fopen(capture,"w");if(fd==0)$fatal(1,"capture open");end
        compare_pixels(1);if(fd)$fclose(fd);
        // Lose stable-source authorization halfway through a new render.
        // The old front must remain byte exact after rejection.
        render(1,1);compare_pixels(0);
        render(0,0);compare_pixels(0);
        tick();
        if(render_publications!=2)$fatal(1,"unexpected publish count");
        $display("CPU steps=%0d confirmed frame=%0d render reads=%0d publications=%0d exact RGB555 comparisons=%0d",steps,front_frame,render_reads,render_publications,pixels);
        $finish;
    end
endmodule
