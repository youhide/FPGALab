// Bounded general DMA subset with eight channel descriptors. CPU
// acknowledges trigger only after conservative whole-transfer validation;
// actual bus ownership begins at the next idle instruction boundary.
// Reverse movement is supported only from defined PPU read ports to WRAM.
// HDMA, conflicts and unsupported A/B regions fail closed.
module snes_apu_dma #(parameter integer MAX_BYTES=32)(
    input logic clk,reset,advance,
    input logic mm_valid,mm_write,
    input logic [23:0] mm_address,
    input logic [7:0] mm_wdata,
    output logic mm_selected,mm_ready,mm_rejected,
    output logic [7:0] mm_rdata,
    input logic frame_open,
    input logic [7:0] free_pages,
    input logic cpu_idle,
    output logic block_cpu,bus_owner,done,fault,master_tick,
    output logic bus_valid,bus_write,
    output logic [23:0] bus_address,
    output logic [7:0] bus_wdata,
    input logic bus_ready,bus_rejected,
    input logic [7:0] bus_rdata,
    input logic restore_valid,
    input logic [455:0] restore_state,
    output logic restore_accepted,
    output logic [455:0] checkpoint
);
    localparam IDLE=0,GLOBAL_DELAY=1,SELECT=2,CHANNEL_DELAY=3,BYTE_DELAY=4,READ=5,WRITE=6,FAULTED=7;
    logic [2:0] phase,channel;
    logic [7:0] pending;
    logic [7:0] dmap[0:7],bbad[0:7],a1b[0:7];
    logic [15:0] a1t[0:7],das[0:7];
    logic [3:0] delay_left;
    logic [1:0] index;
    logic [7:0] held_byte;
    wire [15:0] regaddr=mm_address[15:0];
    wire [2:0] reg_channel=regaddr[6:4];
    wire [3:0] reg_index=regaddr[3:0];
    function automatic [1:0] pattern(input [2:0] mode,input [1:0] i);
        case(mode)
        0,2,6:pattern=0;
        1,5:pattern={1'b0,i[0]};
        3,7:pattern={1'b0,i[1]};
        4:pattern=i;
        default:pattern=0;
        endcase
    endfunction
    function automatic logic defined_b(input [7:0] b,input logic reverse);
        if(reverse)defined_b=b==8'h38||b==8'h39||b==8'h3a||b==8'h3b;else
        case(b)
            8'h00,8'h04,8'h15,8'h16,8'h17,8'h18,8'h19,8'h21,8'h22:defined_b=1;
            default:defined_b=0;
        endcase
    endfunction
    function automatic logic a_allowed(input [7:0] bank,input [15:0] a);
        a_allowed=bank==8'h7e||bank==8'h7f||(!bank[6]&&a<16'h2000)||a[15];
    endfunction
    logic admission;
    integer total,j,k;
    logic [15:0] end_a;
    always_comb begin
        admission=frame_open&&mm_wdata!=0;
        total=0;end_a=0;k=0;
        for(j=0;j<8;j=j+1)if(mm_wdata[j])begin
            total=total+(das[j]==0?65536:32'(das[j]));
            end_a=dmap[j][3]?a1t[j]:dmap[j][4]?a1t[j]-(das[j]-1'b1):a1t[j]+(das[j]-1'b1);
            if((dmap[j][7]&&!(a1b[j]==8'h7e||a1b[j]==8'h7f||(!a1b[j][6]&&a1t[j]<16'h2000&&end_a<16'h2000)))||das[j]==0||das[j]>MAX_BYTES||!a_allowed(a1b[j],a1t[j])||!a_allowed(a1b[j],end_a))
                admission=0;
            // Outside the continuous WRAM banks, do not allow a bounded
            // source run to cross a window or wrap into another aperture.
            if(a1b[j]!=8'h7e&&a1b[j]!=8'h7f&&
                (a1t[j][15]!=end_a[15]||
                 (!a1t[j][15]&&(a1t[j]>=16'h2000||end_a>=16'h2000))))admission=0;
            for(k=0;k<4;k=k+1)
                if(k<das[j]&&!defined_b(bbad[j]+{6'b0,pattern(dmap[j][2:0],k[1:0])},dmap[j][7]))admission=0;
        end
        if(total>MAX_BYTES||total>free_pages)admission=0;
    end
    assign block_cpu=pending!=0||phase!=IDLE;
    assign bus_owner=phase!=IDLE&&phase!=FAULTED;
    assign fault=phase==FAULTED;
    assign master_tick=advance&&(phase==GLOBAL_DELAY||phase==CHANNEL_DELAY||phase==BYTE_DELAY);
    assign bus_valid=phase==READ||phase==WRITE;
    assign bus_write=phase==WRITE;
    assign bus_address=(bus_write^dmap[channel][7])?{8'h00,8'h21,8'(bbad[channel]+pattern(dmap[channel][2:0],index))}:{a1b[channel],a1t[channel]};
    assign bus_wdata=held_byte;
    assign restore_accepted=restore_valid&&!block_cpu&&!mm_valid&&!reset&&restore_state[455:448]==0;
    assign checkpoint[455:448]=pending;
    generate for(genvar n=0;n<8;n=n+1)begin:g
        assign checkpoint[n*56+:56]={dmap[n],bbad[n],a1b[n],a1t[n],das[n]};
    end endgenerate
    always_comb begin
        mm_selected=0;mm_ready=0;mm_rejected=0;mm_rdata=0;
        if(!mm_address[22]&&(regaddr==16'h420b||(regaddr>=16'h4300&&regaddr<=16'h4376&&reg_index<=6)))mm_selected=1;
        if(mm_valid&&mm_selected&&!reset)begin
            if(block_cpu)mm_rejected=1;
            else if(regaddr==16'h420b)begin
                if(mm_write&&admission)mm_ready=1;else mm_rejected=1;
            end else begin
                mm_ready=1;
                case(reg_index)
                0:mm_rdata=dmap[reg_channel];1:mm_rdata=bbad[reg_channel];
                2:mm_rdata=a1t[reg_channel][7:0];3:mm_rdata=a1t[reg_channel][15:8];
                4:mm_rdata=a1b[reg_channel];5:mm_rdata=das[reg_channel][7:0];6:mm_rdata=das[reg_channel][15:8];
                default:mm_rdata=0;
                endcase
            end
        end
    end
    integer i;
    logic [2:0] lowest;
    always_comb begin
        lowest=0;
        for(integer p=7;p>=0;p=p-1)if(pending[p])lowest=p[2:0];
    end
    always_ff @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;pending<=0;channel<=0;index<=0;held_byte<=0;delay_left<=0;done<=0;
            for(i=0;i<8;i=i+1)begin dmap[i]<=0;bbad[i]<=0;a1b[i]<=0;a1t[i]<=0;das[i]<=0;end
        end else begin
            done<=0;
            if(restore_accepted)begin
                pending<=0;
                for(i=0;i<8;i=i+1){dmap[i],bbad[i],a1b[i],a1t[i],das[i]}<=restore_state[i*56+:56];
            end else case(phase)
            IDLE:if(pending!=0&&cpu_idle)begin delay_left<=8;phase<=GLOBAL_DELAY;end
                else if(mm_valid&&mm_ready&&mm_write)begin
                    if(regaddr==16'h420b)pending<=mm_wdata;
                    else case(reg_index)
                        0:dmap[reg_channel]<=mm_wdata;1:bbad[reg_channel]<=mm_wdata;
                        2:a1t[reg_channel][7:0]<=mm_wdata;3:a1t[reg_channel][15:8]<=mm_wdata;
                        4:a1b[reg_channel]<=mm_wdata;5:das[reg_channel][7:0]<=mm_wdata;
                        6:das[reg_channel][15:8]<=mm_wdata;default:;
                    endcase
                end
            GLOBAL_DELAY:if(advance)begin delay_left<=delay_left-1'b1;if(delay_left==1)phase<=SELECT;end
            SELECT:if(pending==0)begin phase<=IDLE;done<=1;end
                else begin channel<=lowest;index<=0;delay_left<=8;phase<=CHANNEL_DELAY;end
            CHANNEL_DELAY:if(advance)begin delay_left<=delay_left-1'b1;if(delay_left==1)begin delay_left<=8;phase<=BYTE_DELAY;end end
            BYTE_DELAY:if(advance)begin delay_left<=delay_left-1'b1;if(delay_left==1)phase<=READ;end
            READ:if(bus_rejected)phase<=FAULTED;else if(bus_ready)begin held_byte<=bus_rdata;phase<=WRITE;end
            WRITE:if(bus_rejected)phase<=FAULTED;else if(bus_ready)begin
                if(!dmap[channel][3])a1t[channel]<=dmap[channel][4]?a1t[channel]-1'b1:a1t[channel]+1'b1;
                das[channel]<=das[channel]-1'b1;index<=index+1'b1;
                if(das[channel]==1)begin pending[channel]<=0;phase<=SELECT;end
                else begin delay_left<=8;phase<=BYTE_DELAY;end
            end
            default:phase<=FAULTED;
            endcase
        end
    end
endmodule
