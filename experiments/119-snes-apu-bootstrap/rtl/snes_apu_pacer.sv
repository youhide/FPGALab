module snes_apu_pacer(
    input logic clk,reset,advance,hold,
    input logic cpu_valid,cpu_write,
    input logic [23:0] cpu_address,
    input logic [7:0] cpu_wdata,
    output logic cpu_ready,cpu_rejected,
    output logic [7:0] cpu_rdata,
    output logic bus_valid,bus_write,
    output logic [23:0] bus_address,
    output logic [7:0] bus_wdata,
    input logic bus_ready,bus_rejected,
    input logic [7:0] bus_rdata,
    output logic master_tick,backend_wait,idle,fastrom,
    input logic restore_valid,restore_fastrom,
    output logic restore_accepted
);
    localparam IDLE=0,DELAY=1,ACCESS=2,FAULT=3;
    logic [1:0] phase;
    logic [3:0] remaining,speed;
    logic memsel;
    snes_access_speed speed_table(cpu_address,fastrom,speed);
    assign idle=phase==IDLE;
    assign restore_accepted=restore_valid&&idle&&!cpu_valid&&!reset;
    assign master_tick=phase==DELAY&&advance&&!hold&&!reset;
    assign backend_wait=phase==ACCESS&&!memsel&&!bus_ready&&!bus_rejected;
    assign bus_valid=phase==ACCESS&&!memsel&&!reset&&!hold;
    assign cpu_ready=phase==ACCESS&&!reset&&!hold&&(memsel?bus_write:bus_ready&&!bus_rejected);
    assign cpu_rejected=phase==FAULT||(phase==ACCESS&&!hold&&(memsel?!bus_write:bus_rejected));
    assign cpu_rdata=memsel?8'b0:bus_rdata;
    always_ff @(posedge clk)begin
        if(reset)begin phase<=IDLE;remaining<=0;bus_address<=0;bus_write<=0;bus_wdata<=0;memsel<=0;fastrom<=0;end
        else case(phase)
            IDLE:if(restore_accepted)fastrom<=restore_fastrom;
                else if(cpu_valid)begin
                    bus_address<=cpu_address;bus_write<=cpu_write;bus_wdata<=cpu_wdata;
                    memsel<=!cpu_address[22]&&cpu_address[15:0]==16'h420d;
                    remaining<=speed;phase<=DELAY;
                end
            DELAY:if(advance&&!hold)begin remaining<=remaining-1'b1;if(remaining==1)phase<=ACCESS;end
            ACCESS:if(cpu_rejected)phase<=FAULT;
                else if(cpu_ready)begin if(memsel)fastrom<=bus_wdata[0];phase<=IDLE;end
            default:phase<=FAULT;
        endcase
    end
endmodule
