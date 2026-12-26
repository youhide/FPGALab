// Bounded speculative audio event history. Only monotonically confirmed frames
// may release events. Pending frame writes replace, never append, their event mask.
module event_gate #(
    parameter integer WINDOW_BITS=3,
    parameter logic[31:0] RESET_FRAME=0
)(
    input logic clk,reset,
    input logic cmd_valid,cmd_confirm,
    input logic[31:0] cmd_frame,
    input logic[1:0] cmd_events,
    output wire cmd_ready,
    output logic done,rejected,
    output logic[31:0] next_frame,
    output wire event_valid,
    input logic event_ready,
    output wire[31:0] event_frame,
    output wire event_kind
);
    localparam integer WINDOW=1<<WINDOW_BITS;
    logic[WINDOW-1:0] occupied;
    logic[31:0] tags[0:WINDOW-1];
    logic[1:0] masks[0:WINDOW-1],remaining;
    logic emitting;
    wire[WINDOW_BITS-1:0] slot=cmd_frame[WINDOW_BITS-1:0];
    wire[WINDOW_BITS-1:0] current=next_frame[WINDOW_BITS-1:0];
    wire[31:0] distance=cmd_frame-next_frame;
    assign cmd_ready=!emitting&&!reset;
    assign event_valid=emitting&&!reset;
    assign event_frame=next_frame;
    assign event_kind=!remaining[0];
    always @(posedge clk)begin
        if(reset)begin
            occupied<=0;remaining<=0;emitting<=0;next_frame<=RESET_FRAME;done<=0;rejected<=0;
        end else begin
            done<=0;rejected<=0;
            if(emitting)begin
                if(event_ready)begin
                    if(remaining==2'b11)remaining<=2'b10;
                    else begin
                        remaining<=0;emitting<=0;occupied[current]<=0;
                        next_frame<=next_frame+32'd1;done<=1;
                    end
                end
            end else if(cmd_valid)begin
                if(!cmd_confirm)begin
                    if(distance<WINDOW)begin
                        occupied[slot]<=1;tags[slot]<=cmd_frame;masks[slot]<=cmd_events;done<=1;
                    end else begin done<=1;rejected<=1;end
                end else if(cmd_frame==next_frame&&occupied[current]&&tags[current]==next_frame)begin
                    if(masks[current]==0)begin
                        occupied[current]<=0;next_frame<=next_frame+32'd1;done<=1;
                    end else begin remaining<=masks[current];emitting<=1;end
                end else begin done<=1;rejected<=1;end
            end
        end
    end
endmodule
