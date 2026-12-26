// Copy a page's before-image only on its first write in a frame.
// State is in bank 0; each retained frame has a reserved undo bank.
// External memory requests are serialized and acknowledged.
module page_undo #(
    parameter integer MEMORY_BITS=12,
    parameter integer PAGE_BITS=5,
    parameter integer WINDOW_BITS=2,
    parameter integer WORDS=1<<MEMORY_BITS,
    parameter integer PAGES=1<<(MEMORY_BITS-PAGE_BITS),
    parameter integer WINDOW=1<<WINDOW_BITS,
    parameter integer ADDR_BITS=$clog2((WINDOW+1)*WORDS)
)(
    input logic clk,reset,
    input logic valid,
    input logic [1:0] op, // begin, write, end, rewind
    input logic [MEMORY_BITS-1:0] write_address,
    input logic [31:0] write_data,target_frame,
    output wire ready,
    output logic done,rejected,fault,frame_open,
    output logic [31:0] published_frame,
    output wire mem_req_valid,mem_req_write,
    output logic [ADDR_BITS-1:0] mem_addr,
    output logic [31:0] mem_wdata,
    input logic mem_req_ready,mem_rsp_valid,mem_rsp_error,
    input logic [31:0] mem_rdata,
    output wire mem_rsp_ready
);
    localparam [3:0] IDLE=0,READ_REQ=1,READ_WAIT=2,COPY_REQ=3,COPY_WAIT=4,
        WRITE_REQ=5,WRITE_WAIT=6,SCAN=7,FAULTED=8;
    logic[3:0] phase;
    logic[WINDOW-1:0] occupied;
    logic[31:0] frame_tags[0:WINDOW-1],undo_frame,destination;
    logic[PAGES-1:0] dirty[0:WINDOW-1];
    logic[MEMORY_BITS-PAGE_BITS-1:0] page;
    logic[PAGE_BITS-1:0] offset;
    logic[MEMORY_BITS-1:0] saved_address;
    logic[31:0] saved_data,copy_word;
    logic undoing;
    wire[WINDOW_BITS-1:0] live_slot=published_frame[WINDOW_BITS-1:0];
    wire[WINDOW_BITS-1:0] undo_slot=undo_frame[WINDOW_BITS-1:0];
    wire[WINDOW_BITS-1:0] slot=undoing?undo_slot:live_slot;
    wire[31:0] age=published_frame-target_frame;
    wire[ADDR_BITS-1:0] live_addr=ADDR_BITS'({page,offset});
    wire[ADDR_BITS-1:0] log_addr=ADDR_BITS'((32'(slot)+1)*WORDS+{page,offset});
    assign ready=phase==IDLE&&!reset;
    assign mem_req_valid=(phase==READ_REQ||phase==COPY_REQ||phase==WRITE_REQ)&&!reset;
    assign mem_req_write=phase==COPY_REQ||phase==WRITE_REQ;
    assign mem_rsp_ready=(phase==READ_WAIT||phase==COPY_WAIT||phase==WRITE_WAIT)&&!reset;

    always @* begin
        mem_addr=0;mem_wdata=0;
        case(phase)
            READ_REQ:mem_addr=undoing?log_addr:live_addr;
            COPY_REQ:begin mem_addr=undoing?live_addr:log_addr;mem_wdata=copy_word;end
            WRITE_REQ:begin mem_addr=ADDR_BITS'(saved_address);mem_wdata=saved_data;end
            default:begin end
        endcase
    end

    task automatic quarantine;
        begin phase<=FAULTED;fault<=1;done<=1;rejected<=1;end
    endtask
    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;occupied<=0;published_frame<=0;frame_open<=0;
            page<=0;offset<=0;saved_address<=0;saved_data<=0;copy_word<=0;
            undo_frame<=0;destination<=0;undoing<=0;done<=0;rejected<=0;fault<=0;
        end else begin
            done<=0;rejected<=0;
            case(phase)
                IDLE:if(valid)begin
                    if(op==0&&!frame_open)begin
                        // Evict the old entry only when a new frame begins.
                        occupied[live_slot]<=1;frame_tags[live_slot]<=published_frame;
                        dirty[live_slot]<=0;frame_open<=1;done<=1;undoing<=0;
                    end else if(op==1&&frame_open)begin
                        saved_address<=write_address;saved_data<=write_data;
                        page<=write_address[MEMORY_BITS-1:PAGE_BITS];offset<=0;undoing<=0;
                        if(dirty[live_slot][write_address[MEMORY_BITS-1:PAGE_BITS]])phase<=WRITE_REQ;
                        else phase<=READ_REQ;
                    end else if(op==2&&frame_open)begin
                        frame_open<=0;published_frame<=published_frame+32'd1;done<=1;
                    end else if(op==3&&!frame_open&&age>=1&&age<=WINDOW&&
                            occupied[target_frame[WINDOW_BITS-1:0]]&&frame_tags[target_frame[WINDOW_BITS-1:0]]==target_frame)begin
                        undoing<=1;undo_frame<=published_frame-1;destination<=target_frame;
                        page<=0;offset<=0;phase<=SCAN;
                    end else begin done<=1;rejected<=1;end
                end
                READ_REQ:if(mem_req_ready)phase<=READ_WAIT;
                READ_WAIT:if(mem_rsp_valid)begin
                    if(mem_rsp_error)quarantine();
                    else begin copy_word<=mem_rdata;phase<=COPY_REQ;end
                end
                COPY_REQ:if(mem_req_ready)phase<=COPY_WAIT;
                COPY_WAIT:if(mem_rsp_valid)begin
                    if(mem_rsp_error)quarantine();
                    else if(offset=={PAGE_BITS{1'b1}})begin
                        offset<=0;
                        if(undoing)begin
                            if(page==PAGES-1)begin
                                occupied[undo_slot]<=0;
                                if(undo_frame==destination)begin published_frame<=destination;undoing<=0;done<=1;phase<=IDLE;end
                                else begin undo_frame<=undo_frame-1;page<=0;phase<=SCAN;end
                            end else begin page<=page+1'b1;phase<=SCAN;end
                        end else begin
                            dirty[live_slot][page]<=1;phase<=WRITE_REQ;
                        end
                    end else begin offset<=offset+1'b1;phase<=READ_REQ;end
                end
                WRITE_REQ:if(mem_req_ready)phase<=WRITE_WAIT;
                WRITE_WAIT:if(mem_rsp_valid)begin
                    if(mem_rsp_error)quarantine();
                    else begin done<=1;phase<=IDLE;end
                end
                SCAN:begin
                    if(!occupied[undo_slot]||frame_tags[undo_slot]!=undo_frame)quarantine();
                    else if(dirty[undo_slot][page])phase<=READ_REQ;
                    else if(page==PAGES-1)begin
                        occupied[undo_slot]<=0;
                        if(undo_frame==destination)begin published_frame<=destination;undoing<=0;done<=1;phase<=IDLE;end
                        else begin undo_frame<=undo_frame-1;page<=0;end
                    end else page<=page+1'b1;
                end
                FAULTED:phase<=FAULTED;
                default:quarantine();
            endcase
        end
    end
endmodule
