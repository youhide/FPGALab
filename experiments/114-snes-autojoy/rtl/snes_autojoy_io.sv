// Instruction-boundary CPU I/O subset. Raster events are explicit,
// not a claim of 5A22 master-clock or interrupt pin timing.
module snes_autojoy_io #(parameter [3:0] CPU_VERSION=4'd2)(
    input logic clk,reset,master_tick,
    input logic valid,write,
    input logic [23:0] address,
    input logic [7:0] wdata,mdr,
    output logic selected,ready,rejected,
    output logic [7:0] rdata,
    input logic vblank,hblank,dot_tick,
    input logic [8:0] hcount,vcount,
    input logic [11:0] pad1,pad2, // B at bit 11 through R at bit 0
    input logic nmi_accepted,
    output logic nmi_pending,irq_level,
    input logic restore_valid,
    input logic [143:0] restore_state,
    output logic restore_accepted,
    output logic [143:0] checkpoint
);
    logic nmi_enable,auto_enable;
    logic [12:0] remaining;
    logic [31:0] pending,result;
    wire auto_busy=remaining!=0;
    // Fixed nominal start within measured first-VBlank-line range.
    wire auto_start=master_tick&&dot_tick&&vblank&&vcount==225&&hcount==74&&auto_enable;
    logic [1:0] irq_mode;
    logic [8:0] htime,vtime;
    logic nmi_flag,irq_flag,previous_vblank,latch;
    logic [15:0] shift1,shift2;
    wire vstart=vblank&&!previous_vblank;
    wire irq_match=dot_tick &&
        ((irq_mode==2'b01 && hcount==htime) ||
         (irq_mode==2'b10 && hcount==0 && vcount==vtime) ||
         (irq_mode==2'b11 && hcount==htime && vcount==vtime));
    wire irq_enabled=irq_mode!=0;
    wire accept=valid&&selected&&ready;
    wire [15:0] regaddr=address[15:0];
    assign irq_level=irq_flag&&irq_enabled;
    assign checkpoint={2'b0,result,pending,remaining,auto_enable,6'b0,nmi_enable,irq_mode,htime,vtime,nmi_flag,nmi_pending,
                       irq_flag,previous_vblank,latch,shift1,shift2};
    // CPU bus must be idle; the coordinator must restore related CPU,
    // memory, event scheduler and global MDR at the same boundary.
    assign restore_accepted=restore_valid&&!valid&&!reset&&restore_state[143:142]==0&&restore_state[77:65]<=4224&&restore_state[63:58]==0;
    always_comb begin
        selected=0;ready=0;rejected=0;rdata=mdr;
        if(!address[22]) begin
            case(regaddr)
            16'h4016,16'h4017,16'h4200,16'h4207,16'h4208,16'h4209,16'h420a,
            16'h4210,16'h4211,16'h4212,16'h4218,16'h4219,16'h421a,16'h421b,16'h421c,16'h421d,16'h421e,16'h421f:selected=1;
            default:;
            endcase
        end
        if(valid&&selected&&!reset) begin
            if(write) case(regaddr)
                16'h4016:if(auto_busy||auto_start) rejected=1;else ready=1;
                16'h4207,16'h4208,16'h4209,16'h420a:ready=1;
                16'h4200:if(auto_busy||auto_start) rejected=1;else ready=1;
                default:rejected=1;
            endcase
            else case(regaddr)
                16'h4016:if(auto_busy||auto_start)rejected=1;else begin ready=1;rdata={mdr[7:2],1'b0,latch?pad1[11]:shift1[15]};end
                16'h4017:if(auto_busy||auto_start)rejected=1;else begin ready=1;rdata={mdr[7:5],3'b111,1'b0,latch?pad2[11]:shift2[15]};end
                16'h4210:begin ready=1;rdata={nmi_flag,mdr[6:4],CPU_VERSION};end
                16'h4211:begin ready=1;rdata={irq_flag,mdr[6:0]};end
                16'h4212:begin ready=1;rdata={vblank,hblank,mdr[5:1],auto_busy};end
                16'h4218,16'h4219,16'h421a,16'h421b,16'h421c,16'h421d,16'h421e,16'h421f:
                    if(auto_busy||auto_start)rejected=1;
                    else begin
                        ready=1;
                        case(regaddr[2:0])
                        0:rdata=result[7:0];1:rdata=result[15:8];2:rdata=result[23:16];3:rdata=result[31:24];
                        default:rdata=0;
                        endcase
                    end
                default:rejected=1;
            endcase
        end
    end
    always_ff @(posedge clk) begin
        if(reset) begin
            auto_enable<=0;remaining<=0;pending<=0;result<=0;nmi_enable<=0;irq_mode<=0;htime<=9'h1ff;vtime<=9'h1ff;
            nmi_flag<=0;nmi_pending<=0;irq_flag<=0;previous_vblank<=0;
            latch<=0;shift1<=16'hffff;shift2<=16'hffff;
        end else if(restore_accepted) begin
            {result,pending,remaining,auto_enable}<=restore_state[141:64];
            {nmi_enable,irq_mode,htime,vtime,nmi_flag,nmi_pending,
             irq_flag,previous_vblank,latch,shift1,shift2}<=restore_state[57:0];
        end else begin
            previous_vblank<=vblank;
            if(auto_start)begin remaining<=4224;pending<={pad2,4'b0,pad1,4'b0};end
            else if(master_tick&&auto_busy)begin
                remaining<=remaining-1'b1;
                if(remaining==1)begin result<=pending;latch<=0;shift1<='1;shift2<='1;end
            end
            if(nmi_accepted) nmi_pending<=0;
            if(!vblank) nmi_flag<=0;
            if(accept) begin
                if(write) case(regaddr)
                16'h4016:begin
                    latch<=wdata[0];
                    if(latch&&!wdata[0]) begin shift1<={pad1,4'b0};shift2<={pad2,4'b0};end
                end
                16'h4200:begin
                    auto_enable<=wdata[0];nmi_enable<=wdata[7];irq_mode<=wdata[5:4];
                    if(!nmi_enable&&wdata[7]&&nmi_flag&&vblank) nmi_pending<=1;
                    if(wdata[5:4]==0) irq_flag<=0;
                end
                16'h4207:htime[7:0]<=wdata;
                16'h4208:htime[8]<=wdata[0];
                16'h4209:vtime[7:0]<=wdata;
                16'h420a:vtime[8]<=wdata[0];
                default:;
                endcase
                else case(regaddr)
                16'h4016:if(!latch) shift1<={shift1[14:0],1'b1};
                16'h4017:if(!latch) shift2<={shift2[14:0],1'b1};
                16'h4210:nmi_flag<=0;
                16'h4211:irq_flag<=0;
                default:;
                endcase
            end
            // Defined model priority: event capture wins over same-tick
            // read-clear/ack. Physical 5A22 coincidence timing is unqualified.
            if(vstart) begin
                nmi_flag<=1;
                if(nmi_enable||(accept&&write&&regaddr==16'h4200&&wdata[7])) nmi_pending<=1;
            end
            if(irq_match&&!(accept&&write&&regaddr==16'h4200&&wdata[5:4]==0)) irq_flag<=1;
        end
    end
endmodule
