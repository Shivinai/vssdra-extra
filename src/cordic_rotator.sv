`timescale 1ns / 1ps

module cordic_rotator #(
    parameter int WIDTH = 19,
    parameter int SHIFT_WIDTH = 3
) (
    input logic DIR,
    input logic [SHIFT_WIDTH-1:0] SHIFT,
    input logic signed [WIDTH-1:0] DIN_X,
    input logic signed [WIDTH-1:0] DIN_Y,
    output logic signed [WIDTH-1:0] DOUT_X,
    output logic signed [WIDTH-1:0] DOUT_Y
);
    logic signed [WIDTH-1:0] SHIFTED_X;
    logic signed [WIDTH-1:0] SHIFTED_Y;

    assign SHIFTED_X = DIN_X >>> SHIFT;
    assign SHIFTED_Y = DIN_Y >>> SHIFT;

    always_comb begin
        if (DIR) begin
            DOUT_X = DIN_X - SHIFTED_Y;
            DOUT_Y = DIN_Y + SHIFTED_X;
        end else begin
            DOUT_X = DIN_X + SHIFTED_Y;
            DOUT_Y = DIN_Y - SHIFTED_X;
        end
    end

endmodule
