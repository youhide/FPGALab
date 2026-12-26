// Independent implementation of the canonical rally state machine.
// One step is accepted per rising edge with step=1; clocks can otherwise run freely.
module rally (
    input logic clk, reset, step, restore,
    input logic [1:0] p1, p2,
    input logic [127:0] checkpoint,
    output logic [127:0] state
);
    localparam logic [127:0] INITIAL = {24'b0, 16'b0, 16'b0, 6'b0,
        2'b11, 8'd60, 8'd80, 8'd48, 8'd48, 32'b0};

    logic [31:0] frame;
    logic [7:0] left_y, right_y, x, y;
    logic east, south;
    logic [15:0] left_score, right_score;
    logic [127:0] next_state;

    function automatic logic [7:0] paddle(input logic [7:0] pos, input logic [1:0] buttons);
        case (buttons)
            2'b01: paddle = (pos < 2) ? 8'd0 : pos - 8'd2;
            2'b10: paddle = (pos > 94) ? 8'd96 : pos + 8'd2;
            default: paddle = pos;
        endcase
    endfunction

    always @* begin
        frame = state[31:0] + 32'd1;
        left_y = paddle(state[39:32], p1);
        right_y = paddle(state[47:40], p2);
        x = state[55:48];
        y = state[63:56];
        east = state[64];
        south = state[65];
        left_score = state[87:72];
        right_score = state[103:88];

        if (y == 0) south = 1;
        if (y == 119) south = 0;
        y = south ? y + 8'd1 : y - 8'd1;
        if ((!east) && (x == 8) && (y >= left_y) && (y < left_y + 8'd24))
            east = 1;
        else if (east && (x == 151) && (y >= right_y) && (y < right_y + 8'd24))
            east = 0;
        if (east && x == 159) begin
            left_score = left_score + 16'd1;
            x = 80; y = 60; east = 0;
        end else if ((!east) && x == 0) begin
            right_score = right_score + 16'd1;
            x = 80; y = 60; east = 1;
        end else begin
            x = east ? x + 8'd1 : x - 8'd1;
        end
        next_state = {24'b0, right_score, left_score, 6'b0, south, east,
            y, x, right_y, left_y, frame};
    end

    // The adapter must only request restore with a validated canonical checkpoint.
    // Reject invalid snapshots locally as well, so malformed data cannot corrupt state.
    wire valid = checkpoint[127:104] == 0 && checkpoint[71:66] == 0 &&
        checkpoint[39:32] <= 96 && checkpoint[47:40] <= 96 &&
        checkpoint[55:48] <= 159 && checkpoint[63:56] <= 119;

    always @(posedge clk) begin
        if (reset) state <= INITIAL;
        else if (restore) begin
            if (valid) state <= checkpoint;
        end
        else if (step) state <= next_state;
    end
endmodule
