// Bounded unsigned 5A22 arithmetic register model. Results become
// observable after 8/16 nominal six-master-tick iteration intervals.
// Intermediate hardware result visibility and overlapping operations
// are not claimed; early result reads and busy writes fail closed.
module snes_cpu_math(
    input logic clk,reset,master_tick,
    input logic valid,write,
    input logic [23:0] address,
    input logic [7:0] wdata,
    output logic selected,ready,rejected,
    output logic [7:0] rdata,
    output logic busy,
    input logic restore_valid,
    input logic [111:0] restore_state,
    output logic restore_accepted,
    output logic [111:0] checkpoint
);
    logic [7:0] multiplicand,factor;
    logic [15:0] dividend,quotient,result,shift;
    logic [16:0] work;
    logic dividing;
    logic [4:0] remaining;
    logic [2:0] phase;
    wire [15:0] regaddr=address[15:0];
    wire [16:0] trial={work[15:0],shift[15]};
    wire take=trial>={9'b0,factor};
    wire [16:0] divide_work=take?trial-{9'b0,factor}:trial;
    wire [15:0] divide_shift={shift[14:0],take};
    wire [16:0] multiply_work=work+(factor[0]?{1'b0,shift}:17'b0);
    assign busy=remaining!=0;
    assign checkpoint={6'b0,multiplicand,dividend,quotient,result,dividing,remaining,phase,shift,work,factor};
    // Validate the retained arithmetic phase before applying restore.
    wire [4:0] resto=restore_state[48:44];
    wire [2:0] restp=restore_state[43:41];
    wire canonical=restore_state[111:106]==0&&restp<6&&resto<=16&&
        (restore_state[49]||resto<=8)&&(resto!=0||restp==0);
    assign restore_accepted=restore_valid&&!valid&&!master_tick&&!reset&&canonical;
    always_comb begin
        selected=0;ready=0;rejected=0;rdata=0;
        if(!address[22])case(regaddr)
            16'h4202,16'h4203,16'h4204,16'h4205,16'h4206,16'h4214,16'h4215,16'h4216,16'h4217:selected=1;
            default:;
        endcase
        if(valid&&selected&&!reset)begin
            if(busy)rejected=1;
            else if(write)case(regaddr)
                16'h4202,16'h4203,16'h4204,16'h4205,16'h4206:ready=1;
                default:rejected=1;
            endcase
            else case(regaddr)
                16'h4214:begin ready=1;rdata=quotient[7:0];end
                16'h4215:begin ready=1;rdata=quotient[15:8];end
                16'h4216:begin ready=1;rdata=result[7:0];end
                16'h4217:begin ready=1;rdata=result[15:8];end
                default:rejected=1;
            endcase
        end
    end
    always_ff @(posedge clk)begin
        if(reset)begin
            multiplicand<=8'hff;dividend<=16'hffff;quotient<=0;result<=0;
            dividing<=0;remaining<=0;phase<=0;shift<=0;work<=0;factor<=0;
        end else if(restore_accepted)
            {multiplicand,dividend,quotient,result,dividing,remaining,phase,shift,work,factor}<=restore_state[105:0];
        else if(valid&&selected&&ready&&write)case(regaddr)
            16'h4202:multiplicand<=wdata;
            16'h4203:begin dividing<=0;remaining<=8;phase<=0;shift<={8'b0,multiplicand};work<=0;factor<=wdata;end
            16'h4204:dividend[7:0]<=wdata;
            16'h4205:dividend[15:8]<=wdata;
            16'h4206:begin dividing<=1;remaining<=16;phase<=0;shift<=dividend;work<=0;factor<=wdata;end
            default:;
        endcase
        else if(busy&&master_tick)begin
            if(phase==5)begin phase<=0;remaining<=remaining-1'b1;
                if(dividing)begin
                    work<=divide_work;shift<=divide_shift;
                    if(remaining==1)begin quotient<=divide_shift;result<=divide_work[15:0];end
                end else begin
                    work<=multiply_work;shift<=shift<<1;factor<=factor>>1;
                    if(remaining==1)result<=multiply_work[15:0];
                end
            end else phase<=phase+1'b1;
        end
    end
endmodule
