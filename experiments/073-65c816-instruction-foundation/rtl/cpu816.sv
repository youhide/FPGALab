// Original, instruction-stepped W65C816 ISA subset.
// The bus is an abstract byte request/accept interface, not a pin-level CPU.
module cpu816 (
    input logic clk, reset,
    input logic step,
    output logic idle, done, fault,
    output logic bus_valid, bus_write,
    output logic [23:0] bus_addr,
    output logic [7:0] bus_wdata,
    input logic bus_ready,
    input logic [7:0] bus_rdata,
    input logic restore_valid,
    input logic [127:0] restore_state,
    output logic restore_accepted,
    output logic [127:0] checkpoint
);
    typedef enum logic [3:0] {
        RESET_LO, RESET_HI, IDLE, FETCH, OP1, OP2, OP3,
        READ_LO, READ_HI, WRITE_LO, WRITE_HI
    } phase_t;
    phase_t phase;
    logic [15:0] a,x,y,s,d,pc;
    logic [7:0] pbr,dbr,p,opcode,lo,hi;
    logic e;
    logic [23:0] data_addr;
    logic [15:0] store_value;
    logic [7:0] reset_lo;
    wire m8 = p[5];
    wire x8 = p[4];
    assign idle = phase == IDLE;
    assign checkpoint = {7'b0,e,p,pbr,dbr,pc,d,s,y,x,a};

    function automatic logic canonical(input logic [127:0] v);
        logic [7:0] flags;
        begin
            flags = v[119:112];
            canonical = v[127:121] == 0 &&
                (!v[120] || (flags[5:4] == 2'b11 && v[63:56] == 8'h01)) &&
                (!flags[4] || (v[31:24] == 0 && v[47:40] == 0));
        end
    endfunction
    function automatic logic immediate(input logic [7:0] op);
        case(op)
            8'ha9,8'ha2,8'ha0,8'h69,8'h49,8'h29,8'h09: immediate=1;
            default: immediate=0;
        endcase
    endfunction
    function automatic logic wide_operand(input logic [7:0] op);
        wide_operand = (op==8'ha2 || op==8'ha0) ? !x8 : !m8;
    endfunction
    function automatic logic mem_op(input logic [7:0] op);
        case(op)
            8'had,8'h8d,8'haf,8'h8f: mem_op=1;
            default: mem_op=0;
        endcase
    endfunction
    function automatic logic long_op(input logic [7:0] op);
        long_op=(op==8'haf || op==8'h8f || op==8'h5c);
    endfunction
    function automatic logic store_op(input logic [7:0] op);
        store_op=(op==8'h8d || op==8'h8f);
    endfunction
    task automatic finish;
        begin phase<=IDLE; done<=1; end
    endtask
    task automatic trap;
        begin fault<=1; finish(); end
    endtask
    task automatic nz(input logic [15:0] v, input logic eight);
        begin p[7]<=eight ? v[7] : v[15]; p[1]<=eight ? v[7:0]==0 : v==0; end
    endtask
    task automatic load_a(input logic [15:0] v);
        begin
            if(m8) a[7:0]<=v[7:0]; else a<=v;
            nz(v,m8);
        end
    endtask
    task automatic execute_immediate(input logic [15:0] v);
        logic [15:0] result;
        logic [16:0] sum;
        begin
            case(opcode)
                8'ha9: load_a(v);
                8'ha2: begin x<=x8?{8'b0,v[7:0]}:v; nz(v,x8); end
                8'ha0: begin y<=x8?{8'b0,v[7:0]}:v; nz(v,x8); end
                8'h49: load_a(a^v);
                8'h29: load_a(a&v);
                8'h09: load_a(a|v);
                8'h69: begin
                    // Decimal arithmetic is explicitly unsupported.
                    if(p[3]) fault<=1;
                    else begin
                        sum=m8 ? ({9'b0,a[7:0]}+{9'b0,v[7:0]}+p[0]) :
                                 ({1'b0,a}+{1'b0,v}+p[0]);
                        result=sum[15:0]; load_a(result);
                        p[0]<=m8?sum[8]:sum[16];
                        p[6]<=m8 ? (~(a[7]^v[7])&(a[7]^result[7])) :
                                   (~(a[15]^v[15])&(a[15]^result[15]));
                    end
                end
                default: fault<=1;
            endcase
            finish();
        end
    endtask
    task automatic set_p(input logic [7:0] v);
        logic [7:0] q;
        begin
            q=e?(v|8'h30):v; p<=q;
            if(q[4]) begin x[15:8]<=0; y[15:8]<=0; end
        end
    endtask
    task automatic start_mem(input logic [23:0] addr);
        begin
            // The initial subset deliberately rejects the word access
            // at a bank boundary rather than claim unverified wrapping.
            if(!m8 && addr[15:0]==16'hffff) trap();
            else begin
                data_addr<=addr; store_value<=a;
                phase<=store_op(opcode)?WRITE_LO:READ_LO;
            end
        end
    endtask
    always @* begin
        bus_valid=1; bus_write=0; bus_addr=0; bus_wdata=0;
        case(phase)
            RESET_LO: bus_addr=24'h00fffc;
            RESET_HI: bus_addr=24'h00fffd;
            FETCH,OP1,OP2,OP3: bus_addr={pbr,pc};
            READ_LO: bus_addr=data_addr;
            READ_HI: bus_addr=data_addr+24'd1;
            WRITE_LO: begin bus_addr=data_addr; bus_write=1; bus_wdata=store_value[7:0]; end
            WRITE_HI: begin bus_addr=data_addr+24'd1; bus_write=1; bus_wdata=store_value[15:8]; end
            default: bus_valid=0;
        endcase
    end
    always_ff @(posedge clk) begin : sequential
        logic [15:0] increment;
        logic take;
        if(reset) begin
            phase<=RESET_LO; a<=0; x<=0; y<=0; s<=16'h01ff; d<=0;
            pc<=0; pbr<=0; dbr<=0; p<=8'h34; e<=1;
            lo<=0; hi<=0; opcode<=0; store_value<=0; data_addr<=0; reset_lo<=0;
            done<=0; fault<=0; restore_accepted<=0;
        end else begin
            done<=0; restore_accepted<=0;
            if(phase==IDLE) begin
                if(restore_valid) begin
                    if(canonical(restore_state)) begin
                        {e,p,pbr,dbr,pc,d,s,y,x,a}<=restore_state[120:0];
                        restore_accepted<=1; fault<=0;
                    end
                end else if(step && !fault) phase<=FETCH;
            end else if(bus_valid && bus_ready) begin
                case(phase)
                    RESET_LO: begin reset_lo<=bus_rdata; phase<=RESET_HI; end
                    RESET_HI: begin pc<={bus_rdata,reset_lo}; phase<=IDLE; end
                    FETCH: begin
                        opcode<=bus_rdata; pc<=pc+16'd1;
                        case(bus_rdata)
                            8'h18: begin p[0]<=0; finish(); end
                            8'h38: begin p[0]<=1; finish(); end
                            8'hd8: begin p[3]<=0; finish(); end
                            8'hf8: begin p[3]<=1; finish(); end
                            8'hfb: begin
                                e<=p[0]; p[0]<=e;
                                if(p[0]) begin
                                    p[5:4]<=2'b11; s[15:8]<=8'h01;
                                    x[15:8]<=0; y[15:8]<=0;
                                end
                                finish();
                            end
                            8'he8,8'hca: begin
                                increment=bus_rdata==8'he8 ?x+16'd1:x-16'd1;
                                x<=x8?{8'b0,increment[7:0]}:increment;
                                nz(increment,x8); finish();
                            end
                            8'hc8,8'h88: begin
                                increment=bus_rdata==8'hc8 ?y+16'd1:y-16'd1;
                                y<=x8?{8'b0,increment[7:0]}:increment;
                                nz(increment,x8); finish();
                            end
                            8'hea: finish();
                            8'hc2,8'he2,8'ha9,8'ha2,8'ha0,8'h69,8'h49,8'h29,8'h09,
                            8'had,8'h8d,8'haf,8'h8f,8'h4c,8'h5c,
                            8'h80,8'hd0,8'hf0,8'h90,8'hb0: phase<=OP1;
                            default: trap();
                        endcase
                    end
                    OP1: begin
                        pc<=pc+16'd1; lo<=bus_rdata;
                        if(opcode==8'hc2 || opcode==8'he2) begin
                            set_p(opcode==8'hc2 ?p&~bus_rdata:p|bus_rdata); finish();
                        end else if(immediate(opcode)) begin
                            if(wide_operand(opcode)) phase<=OP2;
                            else execute_immediate({8'b0,bus_rdata});
                        end else if(mem_op(opcode)||opcode==8'h4c||opcode==8'h5c)
                            phase<=OP2;
                        else begin
                            take=(opcode==8'h80)||(opcode==8'hd0&&!p[1])||
                                 (opcode==8'hf0&&p[1])||(opcode==8'h90&&!p[0])||
                                 (opcode==8'hb0&&p[0]);
                            if(take) pc<=pc+16'd1+{{8{bus_rdata[7]}},bus_rdata};
                            finish();
                        end
                    end
                    OP2: begin
                        pc<=pc+16'd1; hi<=bus_rdata;
                        if(immediate(opcode)) execute_immediate({bus_rdata,lo});
                        else if(long_op(opcode)) phase<=OP3;
                        else if(opcode==8'h4c) begin pc<={bus_rdata,lo}; finish(); end
                        else start_mem({dbr,bus_rdata,lo});
                    end
                    OP3: begin
                        pc<=pc+16'd1;
                        if(opcode==8'h5c) begin pbr<=bus_rdata; pc<={hi,lo}; finish(); end
                        else start_mem({bus_rdata,hi,lo});
                    end
                    READ_LO: begin
                        if(m8) begin load_a({8'b0,bus_rdata}); finish(); end
                        else begin lo<=bus_rdata; phase<=READ_HI; end
                    end
                    READ_HI: begin load_a({bus_rdata,lo}); finish(); end
                    WRITE_LO: begin if(m8) finish(); else phase<=WRITE_HI; end
                    WRITE_HI: finish();
                    default: trap();
                endcase
            end
        end
    end
endmodule
