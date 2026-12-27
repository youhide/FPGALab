// Shared, capacity-bounded before-image pool, independent of the guest CPU.
// All live writes are serialized through this module. Exhaustion rejects a NEW
// page before touching live RAM; already logged pages remain writable.
// An open frame can be aborted; only an explicitly confirmed floor may release
// history. Memory faults quarantine the engine until reset/reinitialization.
module pooled_undo #(
    parameter integer MEMORY_BITS=12,PAGE_BITS=5,WINDOW=4,POOL_BITS=5,
    parameter logic[31:0] RESET_FRAME=0,
    parameter integer WORDS=1<<MEMORY_BITS,
    parameter integer POOL_PAGES=1<<POOL_BITS,
    parameter integer DEPTH=WORDS+POOL_PAGES*(1<<PAGE_BITS),
    parameter integer ADDR_BITS=$clog2(DEPTH)
)(
    input logic clk,reset,valid,
    input logic[2:0] op, // 0 begin, 1 write, 2 end, 3 rewind, 4 abort, 5 release-before
    input logic[MEMORY_BITS-1:0] write_address,
    input logic[31:0] write_data,target_frame,
    output wire ready,
    output logic done,rejected,pool_full,fault,frame_open,
    output logic[31:0] published_frame,retained_floor,
    output logic[POOL_BITS:0] allocated_pages,
    output wire mem_req_valid,mem_req_write,
    output logic[ADDR_BITS-1:0] mem_addr,
    output logic[31:0] mem_wdata,
    input logic mem_req_ready,mem_rsp_valid,mem_rsp_error,
    input logic[31:0] mem_rdata,
    output wire mem_rsp_ready
);
    localparam [3:0] IDLE=0,FIND=1,COPY_READ=2,COPY_READ_WAIT=3,COPY_WRITE=4,COPY_WRITE_WAIT=5,
        LIVE_WRITE=6,LIVE_WRITE_WAIT=7,UNDO_SCAN=8,RELEASE_SCAN=9,FAULTED=10;
    logic[3:0] phase;
    logic[POOL_PAGES-1:0] used;
    logic[31:0] tags[0:POOL_PAGES-1];
    logic[MEMORY_BITS-PAGE_BITS-1:0] pages[0:POOL_PAGES-1];
    logic[POOL_BITS-1:0] scan,slot,free_slot;
    logic free_found,undoing,aborting;
    logic[31:0] undo_frame,destination,copy_word,saved_data;
    logic[MEMORY_BITS-PAGE_BITS-1:0] page;
    logic[PAGE_BITS-1:0] offset;
    logic[MEMORY_BITS-1:0] saved_address;
    wire[ADDR_BITS-1:0] live_addr=ADDR_BITS'({page,offset});
    wire[ADDR_BITS-1:0] log_addr=ADDR_BITS'(WORDS+(32'(slot)<<PAGE_BITS)+32'(offset));
    wire[31:0] retained=published_frame-retained_floor;
    wire[31:0] range_from_floor=target_frame-retained_floor;

    assign ready=phase==IDLE&&!reset;
    assign mem_req_valid=!reset&&(phase==COPY_READ||phase==COPY_WRITE||phase==LIVE_WRITE);
    assign mem_req_write=phase==COPY_WRITE||phase==LIVE_WRITE;
    assign mem_rsp_ready=!reset&&(phase==COPY_READ_WAIT||phase==COPY_WRITE_WAIT||phase==LIVE_WRITE_WAIT);
    always @* begin
        mem_addr=0;mem_wdata=0;
        case(phase)
            COPY_READ:mem_addr=undoing?log_addr:live_addr;
            COPY_WRITE:begin mem_addr=undoing?live_addr:log_addr;mem_wdata=copy_word;end
            LIVE_WRITE:begin mem_addr=ADDR_BITS'(saved_address);mem_wdata=saved_data;end
            default:begin end
        endcase
    end
    task automatic fail_closed;
        begin phase<=FAULTED;fault<=1;done<=1;rejected<=1;end
    endtask
    task automatic allocate(input[POOL_BITS-1:0] index);
        begin
            slot<=index;used[index]<=1;tags[index]<=published_frame;pages[index]<=page;
            allocated_pages<=allocated_pages+1'b1;
            offset<=0;undoing<=0;phase<=COPY_READ;
        end
    endtask
    task automatic advance_undo_scan;
        begin
            if(scan==POOL_BITS'(POOL_PAGES-1))begin
                if(aborting||undo_frame==destination)begin
                    published_frame<=destination;frame_open<=0;phase<=IDLE;done<=1;
                end else begin undo_frame<=undo_frame-1;scan<=0;phase<=UNDO_SCAN;end
            end else begin scan<=scan+1'b1;phase<=UNDO_SCAN;end
        end
    endtask

    always @(posedge clk)begin
        if(reset)begin
            phase<=IDLE;used<=0;allocated_pages<=0;published_frame<=RESET_FRAME;retained_floor<=RESET_FRAME;frame_open<=0;
            scan<=0;slot<=0;free_slot<=0;free_found<=0;undoing<=0;aborting<=0;
            undo_frame<=0;destination<=0;copy_word<=0;saved_data<=0;page<=0;offset<=0;saved_address<=0;
            done<=0;rejected<=0;pool_full<=0;fault<=0;
        end else begin
            done<=0;rejected<=0;pool_full<=0;
            case(phase)
                IDLE:if(valid)begin
                    case(op)
                        0:if(!frame_open&&retained<WINDOW)begin frame_open<=1;done<=1;end
                            else begin done<=1;rejected<=1;end
                        1:if(frame_open)begin
                            page<=write_address[MEMORY_BITS-1:PAGE_BITS];saved_address<=write_address;
                            saved_data<=write_data;scan<=0;free_found<=0;offset<=0;phase<=FIND;
                        end else begin done<=1;rejected<=1;end
                        2:if(frame_open)begin frame_open<=0;published_frame<=published_frame+1;done<=1;end
                            else begin done<=1;rejected<=1;end
                        3:if(!frame_open&&range_from_floor<retained)begin
                            destination<=target_frame;undo_frame<=published_frame-1;scan<=0;
                            undoing<=1;aborting<=0;phase<=UNDO_SCAN;
                        end else begin done<=1;rejected<=1;end
                        4:if(frame_open)begin
                            destination<=published_frame;undo_frame<=published_frame;scan<=0;
                            undoing<=1;aborting<=1;phase<=UNDO_SCAN;
                        end else begin done<=1;rejected<=1;end
                        5:if(!frame_open&&range_from_floor<=retained)begin
                            destination<=target_frame;scan<=0;phase<=RELEASE_SCAN;
                        end else begin done<=1;rejected<=1;end
                        default:begin done<=1;rejected<=1;end
                    endcase
                end
                FIND:begin
                    if(used[scan]&&tags[scan]==published_frame&&pages[scan]==page)phase<=LIVE_WRITE;
                    else if(scan==POOL_BITS'(POOL_PAGES-1))begin
                        if(free_found)allocate(free_slot);
                        else if(!used[scan])allocate(scan);
                        else begin phase<=IDLE;done<=1;rejected<=1;pool_full<=1;end
                    end else begin
                        if(!used[scan]&&!free_found)begin free_found<=1;free_slot<=scan;end
                        scan<=scan+1'b1;
                    end
                end
                COPY_READ:if(mem_req_ready)phase<=COPY_READ_WAIT;
                COPY_READ_WAIT:if(mem_rsp_valid)begin
                    if(mem_rsp_error)fail_closed();
                    else begin copy_word<=mem_rdata;phase<=COPY_WRITE;end
                end
                COPY_WRITE:if(mem_req_ready)phase<=COPY_WRITE_WAIT;
                COPY_WRITE_WAIT:if(mem_rsp_valid)begin
                    if(mem_rsp_error)fail_closed();
                    else if(offset=={PAGE_BITS{1'b1}})begin
                        offset<=0;
                        if(undoing)begin
                            used[slot]<=0;allocated_pages<=allocated_pages-1'b1;advance_undo_scan();
                        end else phase<=LIVE_WRITE;
                    end else begin offset<=offset+1'b1;phase<=COPY_READ;end
                end
                LIVE_WRITE:if(mem_req_ready)phase<=LIVE_WRITE_WAIT;
                LIVE_WRITE_WAIT:if(mem_rsp_valid)begin
                    if(mem_rsp_error)fail_closed();
                    else begin phase<=IDLE;done<=1;end
                end
                UNDO_SCAN:begin
                    if(used[scan]&&tags[scan]==undo_frame)begin
                        slot<=scan;page<=pages[scan];offset<=0;phase<=COPY_READ;
                    end else advance_undo_scan();
                end
                RELEASE_SCAN:begin
                    if(used[scan]&&(tags[scan]-retained_floor)<(destination-retained_floor))begin
                        used[scan]<=0;allocated_pages<=allocated_pages-1'b1;
                    end
                    if(scan==POOL_BITS'(POOL_PAGES-1))begin
                        retained_floor<=destination;phase<=IDLE;done<=1;
                    end else scan<=scan+1'b1;
                end
                default:begin end // faulted is intentionally sticky
            endcase
        end
    end
endmodule
