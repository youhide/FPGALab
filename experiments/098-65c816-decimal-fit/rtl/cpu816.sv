// Original, instruction-stepped W65C816 ISA subset.
// The bus is an abstract byte request/accept interface, not a pin-level CPU.
module cpu816_interrupt (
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
    output logic [127:0] checkpoint,
    // These are boundary inputs, not asynchronous W65C816 pins. The
    // system must retain pending NMI events until acknowledged and include
    // that external state in its own rollback checkpoint.
    input logic irq_level, nmi_pending,
    output logic [1:0] interrupt_accepted
);
    typedef enum logic [5:0] {
        RESET_LO, RESET_HI, IDLE, FETCH, OP1, OP2, OP3,
        READ_LO, READ_HI, WRITE_LO, WRITE_HI,
        PUSH_BANK, PUSH_HI, PUSH_LO, PULL_LO, PULL_HI, PULL_BANK,
        INT_PUSH_BANK, INT_PUSH_HI, INT_PUSH_LO, INT_PUSH_P,
        INT_VEC_LO, INT_VEC_HI, RTI_P, RTI_LO, RTI_HI, RTI_BANK, PTR_LO, PTR_HI, PTR_BANK, RMW_HI, MOVE_READ, MOVE_WRITE
    } phase_t;
    phase_t phase;
    logic [15:0] a,x,y,s,d,pc;
    logic [7:0] pbr,dbr,p,opcode,lo,hi;
    logic e,waiting,stopped;
    logic [23:0] data_addr;
    logic [15:0] pointer_addr;
    logic [15:0] store_value, stack_value, return_value;
    logic [7:0] target_bank;
    logic [7:0] reset_lo;
    logic [15:0] interrupt_pc, interrupt_vector;
    logic [7:0] interrupt_status, vector_lo;
    wire m8 = p[5];
    wire x8 = p[4];
    assign idle = phase == IDLE;
    assign checkpoint = {5'b0,stopped,waiting,e,p,pbr,dbr,pc,d,s,y,x,a};

    function automatic logic canonical(input logic [127:0] v);
        logic [7:0] flags;
        begin
            flags = v[119:112];
            canonical = v[127:123] == 0 && !(v[122]&&v[121]) &&
                (!v[120] || (flags[5:4] == 2'b11 && v[63:56] == 8'h01)) &&
                (!flags[4] || (v[31:24] == 0 && v[47:40] == 0));
        end
    endfunction
    function automatic logic immediate(input logic [7:0] op);
        case(op)
            8'ha9,8'ha2,8'ha0,8'h69,8'h49,8'h29,8'h09,8'he9,8'hc9,8'he0,8'hc0,8'h89: immediate=1;
            default: immediate=0;
        endcase
    endfunction
    function automatic logic wide_operand(input logic [7:0] op);
        wide_operand = (op==8'ha2 || op==8'ha0 || op==8'he0 || op==8'hc0) ? !x8 : !m8;
    endfunction
    // ORA/AND/EOR/ADC/CMP/SBC share the LDA addressing matrix.
    // Decode the operand acquisition independently of the operation.
    function automatic logic alu_memory(input logic [7:0] op);
        logic family,mode;
        begin
            family=op[7:5]!=3'b100&&op[7:5]!=3'b101;
            case(op[4:0])
                5'h01,5'h03,5'h05,5'h07,5'h0d,5'h0f,5'h11,
                5'h12,5'h13,5'h15,5'h17,5'h19,5'h1d,5'h1f: mode=1;
                default:mode=0;
            endcase
            alu_memory=family&&mode;
        end
    endfunction
    function automatic logic rmw_memory(input logic [7:0] op);
        case(op)
            8'h06,8'h16,8'h0e,8'h1e,8'h26,8'h36,8'h2e,8'h3e,
            8'h46,8'h56,8'h4e,8'h5e,8'h66,8'h76,8'h6e,8'h7e,
            8'hc6,8'hd6,8'hce,8'hde,8'he6,8'hf6,8'hee,8'hfe,
            8'h04,8'h0c,8'h14,8'h1c: rmw_memory=1;
            default:rmw_memory=0;
        endcase
    endfunction
    function automatic logic bit_memory(input logic [7:0] op);
        bit_memory=op==8'h24||op==8'h34||op==8'h2c||op==8'h3c;
    endfunction
    function automatic logic compare_index_memory(input logic [7:0] op);
        compare_index_memory=op==8'hc4||op==8'hcc||op==8'he4||op==8'hec;
    endfunction
    function automatic logic misc_memory(input logic [7:0] op);
        misc_memory=rmw_memory(op)||bit_memory(op)||compare_index_memory(op);
    endfunction
    function automatic logic [7:0] misc_address(input logic [7:0] op);
        case(op)
            8'h14,8'h04,8'h24,8'hc4,8'he4: misc_address=8'ha5;
            8'h1c,8'h0c,8'h2c,8'hcc,8'hec: misc_address=8'had;
            8'h34:misc_address=8'hb5;
            8'h3c:misc_address=8'hbd;
            default:case(op[4:0])
                5'h06:misc_address=8'ha5;
                5'h16:misc_address=8'hb5;
                5'h0e:misc_address=8'had;
                default:misc_address=8'hbd;
            endcase
        endcase
    endfunction
    wire [7:0] address_opcode=alu_memory(opcode)?{3'b101,opcode[4:0]}:
        misc_memory(opcode)?misc_address(opcode):opcode;
    wire [7:0] operation_opcode=alu_memory(opcode)?{opcode[7:5],5'h09}:opcode;
    function automatic logic direct_op(input logic [7:0] op);
        case(op)
            8'ha5,8'hb5,8'h85,8'h95,8'ha6,8'hb6,8'ha4,8'hb4,
            8'h86,8'h96,8'h84,8'h94,8'h64,8'h74: direct_op=1;
            default: direct_op=0;
        endcase
    endfunction
    function automatic logic mem_op(input logic [7:0] op);
        case(op)
            8'had,8'h8d,8'haf,8'h8f,8'hbd,8'hb9,8'h9d,8'h99,
            8'hbf,8'h9f,8'hae,8'hbe,8'hac,8'hbc,8'h8e,8'h8c,8'h9c,8'h9e: mem_op=1;
            default: mem_op=direct_op(op);
        endcase
    endfunction
    function automatic logic long_op(input logic [7:0] op);
        long_op=(op==8'haf || op==8'h8f || op==8'hbf || op==8'h9f || op==8'h5c || op==8'h22);
    endfunction
    function automatic logic store_op(input logic [7:0] op);
        case(op)
            8'h8d,8'h8f,8'h85,8'h95,8'h9d,8'h99,8'h9f,8'h86,8'h96,
            8'h84,8'h94,8'h8e,8'h8c,8'h64,8'h74,8'h9c,8'h9e,
            8'h92,8'h81,8'h91,8'h87,8'h97,8'h83,8'h93: store_op=1;
            default: store_op=0;
        endcase
    endfunction
    function automatic logic index_width_op(input logic [7:0] op);
        case(op)
            8'ha6,8'hb6,8'ha4,8'hb4,8'h86,8'h96,8'h84,8'h94,
            8'hae,8'hbe,8'hac,8'hbc,8'h8e,8'h8c: index_width_op=1;
            default: index_width_op=0;
        endcase
    endfunction
    function automatic logic memory_eight(input logic [7:0] op);
        memory_eight=(index_width_op(op)||compare_index_memory(op))?x8:m8;
    endfunction
    function automatic logic [15:0] index_offset(input logic [7:0] op);
        case(op)
            8'hb5,8'h95,8'hb4,8'h94,8'h74,8'hbd,8'h9d,8'hbf,8'h9f,8'hbc,8'h9e: index_offset=x;
            8'hb6,8'h96,8'hb9,8'h99,8'hbe: index_offset=y;
            default: index_offset=0;
        endcase
    endfunction
    function automatic logic [23:0] direct_address(input logic [7:0] arg,input logic [7:0] op);
        logic [15:0] offset;
        begin
            offset=d+{8'b0,arg}+index_offset(op);
            // Page-aligned emulation direct addressing wraps in the D page.
            direct_address=(e&&d[7:0]==0)?{8'b0,d[15:8],offset[7:0]}:{8'b0,offset};
        end
    endfunction
    function automatic logic indirect_op(input logic [7:0] op);
        case(op)
            8'hb2,8'ha1,8'hb1,8'ha7,8'hb7,8'hb3,
            8'h92,8'h81,8'h91,8'h87,8'h97,8'h93: indirect_op=1;
            default: indirect_op=0;
        endcase
    endfunction
    function automatic logic indirect_long(input logic [7:0] op);
        indirect_long=op==8'ha7||op==8'h87||op==8'hb7||op==8'h97;
    endfunction
    function automatic logic indirect_x(input logic [7:0] op);
        indirect_x=op==8'ha1||op==8'h81;
    endfunction
    function automatic logic indirect_stack(input logic [7:0] op);
        indirect_stack=op==8'hb3||op==8'h93;
    endfunction
    function automatic logic [15:0] indirect_y(input logic [7:0] op);
        case(op)
            8'hb1,8'h91,8'hb7,8'h97,8'hb3,8'h93: indirect_y=y;
            default: indirect_y=0;
        endcase
    endfunction
    function automatic logic pointer_control(input logic [7:0] op);
        pointer_control=op==8'h6c||op==8'h7c||op==8'hdc||op==8'hfc;
    endfunction
    function automatic logic stack_extended(input logic [7:0] op);
        case(op)
            8'h0b,8'h2b,8'h62,8'hd4,8'hf4,8'hfc,8'h22,8'h6b,8'hab:stack_extended=1;
            default:stack_extended=0;
        endcase
    endfunction
    function automatic logic [15:0] stack_end(input logic[15:0] v);
        stack_end=e?{8'h01,v[7:0]}:v;
    endfunction
    function automatic logic pointer_page_wrap(input logic [7:0] op);
        pointer_page_wrap=e&&d[7:0]==0&&!indirect_long(op)&&!indirect_stack(op)&&!pointer_control(op)&&op!=8'hd4;
    endfunction
    function automatic logic [15:0] pointer_byte(input logic [1:0] offset);
        logic [15:0] incremented;
        begin
            incremented=pointer_addr+{14'b0,offset};
            pointer_byte=pointer_page_wrap(address_opcode)?{pointer_addr[15:8],incremented[7:0]}:incremented;
        end
    endfunction
    function automatic logic [15:0] memory_store(input logic [7:0] op);
        case(op)
            8'h86,8'h96,8'h8e: memory_store=x;
            8'h84,8'h94,8'h8c: memory_store=y;
            8'h64,8'h74,8'h9c,8'h9e: memory_store=0;
            default: memory_store=a;
        endcase
    endfunction
    function automatic logic [15:0] stack_dec(input logic [15:0] v);
        stack_dec=(e&&!(stack_extended(opcode)&&(phase==PUSH_BANK||phase==PUSH_HI||phase==PUSH_LO)))?{8'h01,8'(v[7:0]-8'd1)}:v-16'd1;
    endfunction
    function automatic logic [15:0] stack_inc(input logic [15:0] v);
        stack_inc=(e&&!(stack_extended(opcode)&&(phase==PULL_LO||phase==PULL_HI||phase==PULL_BANK)))?{8'h01,8'(v[7:0]+8'd1)}:v+16'd1;
    endfunction
    function automatic logic stack_wide(input logic [7:0] op);
        case(op)
            8'h48,8'h68: stack_wide=!m8;
            8'hda,8'hfa,8'h5a,8'h7a: stack_wide=!x8;
            8'h20,8'h22,8'h60,8'h6b,8'h0b,8'h2b,8'h62,8'hd4,8'hf4,8'hfc: stack_wide=1;
            default: stack_wide=0;
        endcase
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
    task automatic load_x(input logic [15:0] v);
        begin x<=x8?{8'b0,v[7:0]}:v; nz(v,x8); end
    endtask
    task automatic load_y(input logic [15:0] v);
        begin y<=x8?{8'b0,v[7:0]}:v; nz(v,x8); end
    endtask
    task automatic load_mem(input logic [15:0] v);
        begin
            case(opcode)
                8'ha6,8'hb6,8'hae,8'hbe: load_x(v);
                8'ha4,8'hb4,8'hac,8'hbc: load_y(v);
                default: load_a(v);
            endcase
        end
    endtask
    // Decimal carry lookahead: each raw digit sum independently
    // generates/propagates carry. A decimal-add digit generates
    // carry at raw >= 10 and propagates at == 9; a complemented
    // subtraction digit generates at >= 16 and propagates at == 15.
    // This is exact even for invalid packed digits and avoids a
    // serial correction/addition chain across four nibbles.
    task automatic decimal_a(input logic [15:0] v,input logic subtract);
        logic [15:0] complemented,result;
        logic [4:0] raw[0:3];
        logic [3:0] generate_carry,propagate_carry;
        logic [4:0] carry;
        logic [4:0] digit;
        logic overflow;
        integer n;
        begin
            complemented=subtract?~v:v;
            for(n=0;n<4;n=n+1)begin
                raw[n]={1'b0,a[n*4+:4]}+{1'b0,complemented[n*4+:4]};
                generate_carry[n]=subtract?raw[n]>=5'd16:raw[n]>=5'd10;
                propagate_carry[n]=subtract?raw[n]==5'd15:raw[n]==5'd9;
            end
            carry[0]=p[0];
            carry[1]=generate_carry[0]|(propagate_carry[0]&carry[0]);
            carry[2]=generate_carry[1]|(propagate_carry[1]&generate_carry[0])|
                     ((&propagate_carry[1:0])&carry[0]);
            carry[3]=generate_carry[2]|(propagate_carry[2]&generate_carry[1])|
                     ((&propagate_carry[2:1])&generate_carry[0])|
                     ((&propagate_carry[2:0])&carry[0]);
            carry[4]=generate_carry[3]|(propagate_carry[3]&generate_carry[2])|
                     ((&propagate_carry[3:2])&generate_carry[1])|
                     ((&propagate_carry[3:1])&generate_carry[0])|
                     ((&propagate_carry[3:0])&carry[0]);
            result=0;overflow=0;
            for(n=0;n<4;n=n+1)begin
                digit=raw[n]+{4'b0,carry[n]};
                if((m8&&n==1)||(!m8&&n==3))
                    overflow=~(a[n*4+3]^complemented[n*4+3])&
                              (a[n*4+3]^digit[3]);
                if(subtract&&!carry[n+1])result[n*4+:4]=digit[3:0]-4'd6;
                else if(!subtract&&carry[n+1])result[n*4+:4]=digit[3:0]+4'd6;
                else result[n*4+:4]=digit[3:0];
            end
            load_a(result);p[0]<=m8?carry[2]:carry[4];p[6]<=overflow;
        end
    endtask
    task automatic execute_immediate(input logic [15:0] v);
        logic [15:0] result;
        logic [16:0] sum;
        logic [15:0] lhs;
        logic eight;
        begin
            case(operation_opcode)
                8'ha9: load_a(v);
                8'ha2: begin x<=x8?{8'b0,v[7:0]}:v; nz(v,x8); end
                8'ha0: begin y<=x8?{8'b0,v[7:0]}:v; nz(v,x8); end
                8'h49: load_a(a^v);
                8'h29: load_a(a&v);
                8'h09: load_a(a|v);
                8'he9: begin
                    // Binary subtraction via the complemented operand.
                    if(p[3]) decimal_a(v,1);
                    else begin
                        sum=m8 ? ({9'b0,a[7:0]}+{9'b0,~v[7:0]}+p[0]) :
                                 ({1'b0,a}+{1'b0,~v}+p[0]);
                        result=sum[15:0]; load_a(result);
                        p[0]<=m8?sum[8]:sum[16];
                        p[6]<=m8 ? ((a[7]^v[7])&(a[7]^result[7])) :
                                   ((a[15]^v[15])&(a[15]^result[15]));
                    end
                end
                8'hc9,8'he0,8'hc0: begin
                    lhs=operation_opcode==8'hc9 ? a:operation_opcode==8'he0 ? x:y;
                    eight=operation_opcode==8'hc9 ? m8:x8;
                    result=lhs-v;
                    nz(result,eight);
                    p[0]<=eight?(lhs[7:0]>=v[7:0]):(lhs>=v);
                end
                // Immediate BIT changes Z only, unlike memory BIT.
                8'h89: p[1]<=m8?((a[7:0]&v[7:0])==0):((a&v)==0);
                8'h69: begin
                    if(p[3]) decimal_a(v,0);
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
    task automatic modify_operand(input logic [7:0] op,input logic [15:0] v,input logic accum);
        logic [15:0] value,result,mask,sign;
        begin
            mask=m8?16'h00ff:16'hffff;
            sign=m8?16'h0080:16'h8000;
            value=v&mask;
            case(op)
                8'h0a,8'h06,8'h16,8'h0e,8'h1e:begin
                    result=value<<1;p[0]<=|(value&sign);
                end
                8'h2a,8'h26,8'h36,8'h2e,8'h3e:begin
                    result=(value<<1)|{15'b0,p[0]};p[0]<=|(value&sign);
                end
                8'h4a,8'h46,8'h56,8'h4e,8'h5e:begin
                    result=value>>1;p[0]<=value[0];
                end
                8'h6a,8'h66,8'h76,8'h6e,8'h7e:begin
                    result=(value>>1)|(p[0]?sign:16'b0);p[0]<=value[0];
                end
                8'hc6,8'hd6,8'hce,8'hde:result=value-16'd1;
                8'he6,8'hf6,8'hee,8'hfe:result=value+16'd1;
                8'h04,8'h0c:result=value|a;
                8'h14,8'h1c:result=value&~a;
                default:result=value;
            endcase
            result=result&mask;
            if(op==8'h04||op==8'h0c||op==8'h14||op==8'h1c)
                p[1]<=(a&value&mask)==0;
            else nz(result,m8);
            if(accum)begin
                if(m8)a[7:0]<=result[7:0];else a<=result;
                finish();
            end else begin
                store_value<=result;
                phase<=m8?WRITE_LO:RMW_HI;
            end
        end
    endtask
    task automatic read_complete(input logic [15:0] v);
        logic [15:0] lhs,diff;
        begin
            if(alu_memory(opcode))execute_immediate(v);
            else if(rmw_memory(opcode))modify_operand(opcode,v,0);
            else if(bit_memory(opcode))begin
                p[1]<=m8?((a[7:0]&v[7:0])==0):((a&v)==0);
                p[7]<=m8?v[7]:v[15];p[6]<=m8?v[6]:v[14];finish();
            end else if(compare_index_memory(opcode))begin
                lhs=(opcode==8'he4||opcode==8'hec)?x:y;
                diff=lhs-v;nz(diff,x8);p[0]<=x8?(lhs[7:0]>=v[7:0]):(lhs>=v);finish();
            end else begin load_mem(v);finish();end
        end
    endtask
    task automatic set_p(input logic [7:0] v);
        logic [7:0] q;
        begin
            q=e?(v|8'h30):v; p<=q;
            if(q[4]) begin x[15:8]<=0; y[15:8]<=0; end
        end
    endtask
    task automatic begin_push(input logic [7:0] op,input logic [15:0] value);
        begin stack_value<=value; phase<=stack_wide(op)?PUSH_HI:PUSH_LO; end
    endtask
    task automatic finish_pull(input logic [15:0] value);
        begin
            case(opcode)
                8'h68: load_a(value);
                8'hfa: begin x<=x8?{8'b0,value[7:0]}:value; nz(value,x8); end
                8'h7a: begin y<=x8?{8'b0,value[7:0]}:value; nz(value,x8); end
                8'h28: set_p(value[7:0]);
                8'h2b:begin d<=value;nz(value,0);end
                8'hab:begin dbr<=value[7:0];nz(value,1);end
                8'h60: pc<=value+16'd1;
                default: fault<=1;
            endcase
            finish();
        end
    endtask
    task automatic begin_interrupt(input logic software, input logic [15:0] vector,
                                   input logic [15:0] return_pc);
        begin
            interrupt_pc<=return_pc;
            interrupt_vector<=vector;
            // Native status preserves M/X; emulation pushes the virtual B
            // bit set for software interrupts, clear for hardware interrupts.
            interrupt_status<=e?(software?(p|8'h30):((p|8'h20)&8'hef)):p;
            phase<=e?INT_PUSH_HI:INT_PUSH_BANK;
        end
    endtask
    task automatic start_mem(input logic [23:0] addr);
        begin
            data_addr<=addr; store_value<=memory_store(opcode);
            phase<=store_op(opcode)?WRITE_LO:READ_LO;
        end
    endtask
    task automatic start_pointer(input logic [7:0] arg);
        logic [15:0] addr;
        begin
            addr=(indirect_stack(address_opcode)?s:d)+{8'b0,arg}+(indirect_x(address_opcode)?x:16'b0);
            if(pointer_page_wrap(address_opcode))addr={d[15:8],addr[7:0]};
            // The independent corpus and hardware reference disagree
            // on this exact unaligned E-mode (dp,X) page-end case.
            // Retain the fail-closed boundary until a physical oracle.
            if(e&&indirect_x(address_opcode)&&d[7:0]!=0&&addr[7:0]==8'hff)trap();
            else begin pointer_addr<=addr;phase<=PTR_LO;end
        end
    endtask
    task automatic start_control_pointer(input logic [15:0] base);
        logic [15:0] addr;
        begin
            addr=base+((opcode==8'h7c||opcode==8'hfc)?x:16'b0);
            // Indexed control pointers are read from the program bank,
            // with 16-bit address wrap; unindexed pointers use bank zero.
            pointer_addr<=addr;phase<=PTR_LO;
        end
    endtask
    function automatic logic [23:0] next_data_address(input logic [23:0] addr,input logic [7:0] op);
        // Direct and unindirected stack-relative data remain in
        // bank zero. The other memory modes use the linear 24-bit
        // effective address, including bank-to-bank carry.
        if(direct_op(op)||op==8'ha3||op==8'h83)
            next_data_address={8'b0,16'(addr[15:0]+16'd1)};
        else next_data_address=addr+24'd1;
    endfunction
    always @* begin
        bus_valid=1; bus_write=0; bus_addr=0; bus_wdata=0;
        case(phase)
            RESET_LO: bus_addr=24'h00fffc;
            RESET_HI: bus_addr=24'h00fffd;
            FETCH,OP1,OP2,OP3: bus_addr={pbr,pc};
            MOVE_READ: bus_addr={hi,x};
            MOVE_WRITE:begin bus_addr={target_bank,y};bus_write=1;bus_wdata=store_value[7:0];end
            PTR_LO: bus_addr={((opcode==8'h7c||opcode==8'hfc)?pbr:8'b0),pointer_byte(0)};
            PTR_HI: bus_addr={((opcode==8'h7c||opcode==8'hfc)?pbr:8'b0),pointer_byte(1)};
            PTR_BANK: bus_addr={8'b0,pointer_byte(2)};
            READ_LO: bus_addr=data_addr;
            READ_HI: bus_addr=next_data_address(data_addr,address_opcode);
            WRITE_LO: begin bus_addr=data_addr; bus_write=1; bus_wdata=store_value[7:0]; end
            WRITE_HI,RMW_HI: begin bus_addr=next_data_address(data_addr,address_opcode); bus_write=1; bus_wdata=store_value[15:8]; end
            PUSH_BANK: begin bus_addr={8'b0,s}; bus_write=1; bus_wdata=pbr; end
            PUSH_HI: begin bus_addr={8'b0,s}; bus_write=1; bus_wdata=stack_value[15:8]; end
            PUSH_LO: begin bus_addr={8'b0,s}; bus_write=1; bus_wdata=stack_value[7:0]; end
            PULL_LO,PULL_HI,PULL_BANK,RTI_P,RTI_LO,RTI_HI,RTI_BANK: bus_addr={8'b0,stack_inc(s)};
            INT_PUSH_BANK: begin bus_addr={8'b0,s}; bus_write=1; bus_wdata=pbr; end
            INT_PUSH_HI: begin bus_addr={8'b0,s}; bus_write=1; bus_wdata=interrupt_pc[15:8]; end
            INT_PUSH_LO: begin bus_addr={8'b0,s}; bus_write=1; bus_wdata=interrupt_pc[7:0]; end
            INT_PUSH_P: begin bus_addr={8'b0,s}; bus_write=1; bus_wdata=interrupt_status; end
            INT_VEC_LO: bus_addr={8'b0,interrupt_vector};
            INT_VEC_HI: bus_addr={8'b0,interrupt_vector+16'd1};
            default: bus_valid=0;
        endcase
    end
    always_ff @(posedge clk) begin : sequential
        logic [15:0] increment;
        logic take;
        if(reset) begin
            phase<=RESET_LO; a<=0; x<=0; y<=0; s<=16'h01ff; d<=0;
            pc<=0; pbr<=0; dbr<=0; p<=8'h34; e<=1;waiting<=0;stopped<=0;
            lo<=0; hi<=0; opcode<=0; store_value<=0; data_addr<=0; pointer_addr<=0; reset_lo<=0;
            stack_value<=0; return_value<=0; target_bank<=0;
            interrupt_pc<=0; interrupt_vector<=0; interrupt_status<=0; vector_lo<=0;
            interrupt_accepted<=0;
            done<=0; fault<=0; restore_accepted<=0;
        end else begin
            done<=0; restore_accepted<=0; interrupt_accepted<=0;
            if(phase==IDLE) begin
                if(restore_valid) begin
                    if(canonical(restore_state)) begin
                        {stopped,waiting,e,p,pbr,dbr,pc,d,s,y,x,a}<=restore_state[122:0];
                        restore_accepted<=1; fault<=0;
                    end
                end else if(step && !fault) begin
                    // The instruction-boundary model reports an idle,
                    // zero-bus held step while waiting or stopped. An
                    // administrative checkpoint restore still takes priority.
                    if(stopped||(waiting&&!nmi_pending&&!irq_level))finish();
                    else begin
                        waiting<=0;
                        if(nmi_pending) begin
                            interrupt_accepted<=2;
                            begin_interrupt(0,e?16'hfffa:16'hffea,pc);
                        end else if(irq_level&&!p[2]) begin
                            interrupt_accepted<=1;
                            begin_interrupt(0,e?16'hfffe:16'hffee,pc);
                        end else phase<=FETCH;
                    end
                end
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
                            8'hb8: begin p[6]<=0; finish(); end
                            8'h58: begin p[2]<=0; finish(); end
                            8'h78: begin p[2]<=1; finish(); end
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
                            8'hcb:begin waiting<=1;finish();end
                            8'hdb:begin stopped<=1;finish();end
                            8'h42:phase<=OP1;
                            8'h44,8'h54:phase<=OP1;
                            8'h0a,8'h2a,8'h4a,8'h6a:modify_operand(bus_rdata,a,1);
                            8'haa: begin load_x(a);finish();end
                            8'ha8: begin load_y(a);finish();end
                            8'h8a: begin load_a(x);finish();end
                            8'h98: begin load_a(y);finish();end
                            8'h9b: begin load_y(x);finish();end
                            8'hbb: begin load_x(y);finish();end
                            8'hba: begin load_x(s);finish();end
                            8'h9a: begin s<=e?{8'h01,x[7:0]}:x;finish();end
                            8'h1b: begin s<=e?{8'h01,a[7:0]}:a;finish();end
                            8'h3b: begin a<=s;nz(s,0);finish();end
                            8'h5b: begin d<=a;nz(a,0);finish();end
                            8'h7b: begin a<=d;nz(d,0);finish();end
                            8'heb: begin a<={a[7:0],a[15:8]};nz({8'b0,a[15:8]},1);finish();end
                            8'h1a: begin load_a(a+16'd1);finish();end
                            8'h3a: begin load_a(a-16'd1);finish();end
                            8'h48: begin_push(bus_rdata,a);
                            8'hda: begin_push(bus_rdata,x);
                            8'h5a: begin_push(bus_rdata,y);
                            8'h08: begin_push(bus_rdata,{8'b0,(e?p|8'h30:p)});
                            8'h0b:begin_push(bus_rdata,d);
                            8'h4b:begin_push(bus_rdata,{8'b0,pbr});
                            8'h8b:begin_push(bus_rdata,{8'b0,dbr});
                            8'h68,8'hfa,8'h7a,8'h28,8'h60,8'h2b,8'hab: phase<=PULL_LO;
                            // Extended calls/returns update the full
                            // intermediate stack, then canonicalize in E.
                            8'h22: phase<=OP1;
                            8'h6b: phase<=PULL_LO;
                            8'h40: phase<=RTI_P;
                            8'h00,8'h02,8'h20,8'h62,8'h82,8'hd4,8'hf4,8'h6c,8'h7c,8'hdc,8'hfc: phase<=OP1;
                            8'hc2,8'he2,8'ha9,8'ha2,8'ha0,8'h69,8'h49,8'h29,8'h09,
                            8'had,8'h8d,8'haf,8'h8f,8'h4c,8'h5c,
                            8'ha5,8'hb5,8'h85,8'h95,8'ha6,8'hb6,8'ha4,8'hb4,
                            8'h86,8'h96,8'h84,8'h94,8'h64,8'h74,
                            8'hbd,8'hb9,8'h9d,8'h99,8'hbf,8'h9f,8'hae,8'hbe,
                            8'hac,8'hbc,8'h8e,8'h8c,8'h9c,8'h9e,
                            8'hb2,8'ha1,8'hb1,8'ha7,8'hb7,8'hb3,8'ha3,
                            8'h92,8'h81,8'h91,8'h87,8'h97,8'h93,8'h83,
                            8'he9,8'hc9,8'he0,8'hc0,8'h89,
                            8'h80,8'hd0,8'hf0,8'h90,8'hb0,8'h10,8'h30,8'h50,8'h70: phase<=OP1;
                            default: if(alu_memory(bus_rdata)||misc_memory(bus_rdata))phase<=OP1;else trap();
                        endcase
                    end
                    OP1: begin
                        pc<=pc+16'd1; lo<=bus_rdata;
                        if(opcode==8'h00||opcode==8'h02) begin
                            // BRK/COP consume a signature byte even though
                            // their architectural transfer ignores its value.
                            begin_interrupt(1,opcode==8'h00 ?
                                (e?16'hfffe:16'hffe6):(e?16'hfff4:16'hffe4),pc+16'd1);
                        end else if(opcode==8'h42)finish();
                        else if(opcode==8'h44||opcode==8'h54)phase<=OP2;
                        // JSR (abs,X) pushes the return address BEFORE
                        // fetching its high operand and reading the pointer.
                        // Preserve real aliasing if program and stack overlap.
                        else if(opcode==8'hfc)begin stack_value<=pc+16'd1;phase<=PUSH_HI;end
                        else if(opcode==8'hc2 || opcode==8'he2) begin
                            set_p(opcode==8'hc2 ?p&~bus_rdata:p|bus_rdata); finish();
                        end else if(immediate(opcode)) begin
                            if(wide_operand(opcode)) phase<=OP2;
                            else execute_immediate({8'b0,bus_rdata});
                        end else if(indirect_op(address_opcode)||opcode==8'hd4) start_pointer(bus_rdata);
                        else if(address_opcode==8'ha3||address_opcode==8'h83) start_mem({8'b0,16'(s+{8'b0,bus_rdata})});
                        else if(direct_op(address_opcode)) start_mem(direct_address(bus_rdata,address_opcode));
                        else if(mem_op(address_opcode)||opcode==8'h4c||opcode==8'h5c||opcode==8'h20||opcode==8'h22||opcode==8'h62||opcode==8'h82||opcode==8'hf4||pointer_control(opcode))
                            phase<=OP2;
                        else begin
                            take=(opcode==8'h80)||(opcode==8'hd0&&!p[1])||
                                 (opcode==8'hf0&&p[1])||(opcode==8'h90&&!p[0])||
                                 (opcode==8'hb0&&p[0])||(opcode==8'h10&&!p[7])||
                                 (opcode==8'h30&&p[7])||(opcode==8'h50&&!p[6])||(opcode==8'h70&&p[6]);
                            if(take) pc<=pc+16'd1+{{8{bus_rdata[7]}},bus_rdata};
                            finish();
                        end
                    end
                    OP2: begin
                        pc<=pc+16'd1; hi<=bus_rdata;
                        if(immediate(opcode)) execute_immediate({bus_rdata,lo});
                        else if(opcode==8'h22) phase<=PUSH_BANK;
                        else if(opcode==8'h44||opcode==8'h54)begin target_bank<=lo;phase<=MOVE_READ;end
                        else if(opcode==8'h20) begin stack_value<=pc; phase<=PUSH_HI; end
                        else if(opcode==8'hf4)begin stack_value<={bus_rdata,lo};phase<=PUSH_HI;end
                        else if(opcode==8'h62)begin stack_value<=pc+16'd1+{bus_rdata,lo};phase<=PUSH_HI;end
                        else if(opcode==8'h82)begin pc<=pc+16'd1+{bus_rdata,lo};finish();end
                        else if(pointer_control(opcode))start_control_pointer({bus_rdata,lo});
                        else if(long_op(address_opcode)) phase<=OP3;
                        else if(opcode==8'h4c) begin pc<={bus_rdata,lo}; finish(); end
                        else start_mem({dbr,bus_rdata,lo}+{8'b0,index_offset(address_opcode)});
                    end
                    OP3: begin
                        pc<=pc+16'd1;
                        if(opcode==8'h5c) begin pbr<=bus_rdata; pc<={hi,lo}; finish(); end
                        else if(opcode==8'h22) begin
                            // PBR was already pushed; the bank operand is the saved return PC.
                            target_bank<=bus_rdata; stack_value<=pc; phase<=PUSH_HI;
                        end
                        else start_mem({bus_rdata,hi,lo}+{8'b0,index_offset(address_opcode)});
                    end
                    MOVE_READ:begin store_value<={8'b0,bus_rdata};phase<=MOVE_WRITE;end
                    MOVE_WRITE:begin
                        // Retire one byte and return to the instruction
                        // boundary so an interrupt or checkpoint can
                        // occur between bytes. Count is full-width A.
                        dbr<=target_bank;
                        a<=a-16'd1;
                        x<=x8?{8'b0,8'(opcode==8'h54 ? x[7:0]+8'd1:x[7:0]-8'd1)}:
                              (opcode==8'h54 ? x+16'd1:x-16'd1);
                        y<=x8?{8'b0,8'(opcode==8'h54 ? y[7:0]+8'd1:y[7:0]-8'd1)}:
                              (opcode==8'h54 ? y+16'd1:y-16'd1);
                        if(a!=0)pc<=pc-16'd3;
                        finish();
                    end
                    PTR_LO: begin lo<=bus_rdata;phase<=PTR_HI;end
                    PTR_HI: begin
                        if(indirect_long(address_opcode)||opcode==8'hdc)begin hi<=bus_rdata;phase<=PTR_BANK;end
                        else if(opcode==8'h6c||opcode==8'h7c)begin pc<={bus_rdata,lo};finish();end
                        else if(opcode==8'hfc)begin pc<={bus_rdata,lo};finish();end
                        else if(opcode==8'hd4)begin stack_value<={bus_rdata,lo};phase<=PUSH_HI;end
                        else start_mem({dbr,bus_rdata,lo}+{8'b0,indirect_y(address_opcode)});
                    end
                    PTR_BANK:begin if(opcode==8'hdc)begin pbr<=bus_rdata;pc<={hi,lo};finish();end
                        else start_mem({bus_rdata,hi,lo}+{8'b0,indirect_y(address_opcode)});end
                    READ_LO: begin
                        if(memory_eight(opcode))read_complete({8'b0,bus_rdata});
                        else begin lo<=bus_rdata;phase<=READ_HI;end
                    end
                    READ_HI:read_complete({bus_rdata,lo});
                    RMW_HI:phase<=WRITE_LO;
                    WRITE_LO: begin if(memory_eight(opcode)||rmw_memory(opcode))finish();else phase<=WRITE_HI;end
                    WRITE_HI:finish();
                    PUSH_BANK: begin s<=stack_dec(s); phase<=OP3; end
                    PUSH_HI: begin s<=stack_dec(s); phase<=PUSH_LO; end
                    PUSH_LO: begin
                        s<=stack_end(stack_dec(s));
                        if(opcode==8'hfc)phase<=OP2;
                        else begin
                            if(opcode==8'h20||opcode==8'h22) begin
                                pc<={hi,lo}; if(opcode==8'h22)pbr<=target_bank;
                            end
                            finish();
                        end
                    end
                    PULL_LO: begin
                        s<=stack_inc(s); lo<=bus_rdata;
                        if(stack_wide(opcode)) phase<=PULL_HI;
                        else begin s<=stack_end(stack_inc(s));finish_pull({8'b0,bus_rdata});end
                    end
                    PULL_HI: begin
                        if(opcode==8'h6b) begin s<=stack_inc(s);return_value<={bus_rdata,lo}; phase<=PULL_BANK; end
                        else begin s<=stack_end(stack_inc(s));finish_pull({bus_rdata,lo});end
                    end
                    PULL_BANK: begin
                        s<=stack_end(stack_inc(s)); pbr<=bus_rdata; pc<=return_value+16'd1; finish();
                    end
                    INT_PUSH_BANK: begin s<=stack_dec(s);phase<=INT_PUSH_HI;end
                    INT_PUSH_HI: begin s<=stack_dec(s);phase<=INT_PUSH_LO;end
                    INT_PUSH_LO: begin s<=stack_dec(s);phase<=INT_PUSH_P;end
                    INT_PUSH_P: begin
                        s<=stack_dec(s);p[3]<=0;p[2]<=1;pbr<=0;phase<=INT_VEC_LO;
                    end
                    INT_VEC_LO: begin vector_lo<=bus_rdata;phase<=INT_VEC_HI;end
                    INT_VEC_HI: begin pc<={bus_rdata,vector_lo};finish();end
                    RTI_P: begin s<=stack_inc(s);set_p(bus_rdata);phase<=RTI_LO;end
                    RTI_LO: begin s<=stack_inc(s);lo<=bus_rdata;phase<=RTI_HI;end
                    RTI_HI: begin
                        s<=stack_inc(s);
                        if(e) begin pc<={bus_rdata,lo};finish();end
                        else begin return_value<={bus_rdata,lo};phase<=RTI_BANK;end
                    end
                    RTI_BANK: begin s<=stack_inc(s);pbr<=bus_rdata;pc<=return_value;finish();end
                    default: trap();
                endcase
            end
        end
    end
endmodule

// Compatibility wrapper for the previous rollback integrations.
// A bus/controller that supplies interrupt events uses cpu816_interrupt.
module cpu816 (
    input logic clk,reset,step,
    output logic idle,done,fault,bus_valid,bus_write,
    output logic [23:0] bus_addr,
    output logic [7:0] bus_wdata,
    input logic bus_ready,
    input logic [7:0] bus_rdata,
    input logic restore_valid,
    input logic [127:0] restore_state,
    output logic restore_accepted,
    output logic [127:0] checkpoint
);
    wire [1:0] unused_interrupt_accepted;
    cpu816_interrupt core(clk,reset,step,idle,done,fault,bus_valid,bus_write,
        bus_addr,bus_wdata,bus_ready,bus_rdata,restore_valid,restore_state,
        restore_accepted,checkpoint,1'b0,1'b0,unused_interrupt_accepted);
endmodule
