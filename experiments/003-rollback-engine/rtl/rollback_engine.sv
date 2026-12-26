// Bounded rollback controller for synchronous, checkpointable cores.
// All interfaces are synchronous to clk; no clock gating or host-side replay.
module rollback_engine #(
    parameter integer STATE_BITS = 128,
    parameter integer WINDOW_BITS = 5,
    parameter logic [STATE_BITS-1:0] RESET_CHECKPOINT = 0
) (
    input logic clk, reset,
    input logic valid,
    input logic [1:0] op, // 1=advance, 2=correct; everything else rejected
    input logic [1:0] p1, p2,
    input logic [31:0] correction_frame,
    input logic correction_player,
    input logic [1:0] correction_input,
    output wire ready,
    output logic done, rejected,
    output logic [STATE_BITS-1:0] published_state,
    input logic [STATE_BITS-1:0] core_state,
    output wire core_step, core_restore,
    output wire [1:0] core_p1, core_p2,
    output wire [STATE_BITS-1:0] core_checkpoint
);
    localparam integer WINDOW = 1 << WINDOW_BITS;
    localparam [2:0] IDLE=0, ADVANCE=1, PUBLISH=2, RESTORE=3, PREPARE=4, REPLAY=5;
    logic [2:0] phase;
    logic [STATE_BITS-1:0] checkpoint_ring [0:WINDOW-1];
    logic [3:0] input_ring [0:WINDOW-1];
    logic [WINDOW-1:0] occupied;
    logic [STATE_BITS-1:0] restore_state;
    logic [31:0] end_frame;
    logic [3:0] next_input;
    wire [WINDOW_BITS-1:0] write_slot = core_state[WINDOW_BITS-1:0];
    wire [WINDOW_BITS-1:0] correction_slot = correction_frame[WINDOW_BITS-1:0];
    wire [31:0] age = published_state[31:0] - correction_frame;
    assign ready = phase == IDLE && !reset;
    assign core_step = phase == ADVANCE || phase == REPLAY;
    assign core_restore = phase == RESTORE;
    assign core_p1 = next_input[1:0];
    assign core_p2 = next_input[3:2];
    assign core_checkpoint = restore_state;

    always @(posedge clk) begin
        if (reset) begin
            phase <= IDLE;
            occupied <= 0;
            published_state <= RESET_CHECKPOINT;
            done <= 0;
            rejected <= 0;
            restore_state <= 0;
            end_frame <= 0;
            next_input <= 0;
        end else begin
            done <= 0;
            rejected <= 0;
            case (phase)
                IDLE: begin
                    if (valid) begin
                        if (op == 1) begin
                            checkpoint_ring[write_slot] <= core_state;
                            input_ring[write_slot] <= {p2,p1};
                            occupied[write_slot] <= 1;
                            next_input <= {p2,p1};
                            phase <= ADVANCE;
                        end else if (op == 2 && age >= 1 && age <= WINDOW &&
                            occupied[correction_slot] &&
                            checkpoint_ring[correction_slot][31:0] == correction_frame) begin
                            restore_state <= checkpoint_ring[correction_slot];
                            end_frame <= published_state[31:0];
                            if (correction_player)
                                input_ring[correction_slot][3:2] <= correction_input;
                            else
                                input_ring[correction_slot][1:0] <= correction_input;
                            phase <= RESTORE;
                        end else begin
                            done <= 1;
                            rejected <= 1;
                        end
                    end
                end
                ADVANCE: phase <= PUBLISH;
                PUBLISH: begin
                    published_state <= core_state;
                    done <= 1;
                    phase <= IDLE;
                end
                RESTORE: phase <= PREPARE;
                PREPARE: begin
                    if (core_state[31:0] == end_frame) begin
                        published_state <= core_state;
                        done <= 1;
                        phase <= IDLE;
                    end else begin
                        // Regenerate checkpoints on the corrected timeline.
                        checkpoint_ring[write_slot] <= core_state;
                        next_input <= input_ring[write_slot];
                        phase <= REPLAY;
                    end
                end
                REPLAY: phase <= PREPARE;
                default: phase <= IDLE;
            endcase
        end
    end
endmodule
