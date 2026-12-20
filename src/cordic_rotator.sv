`timescale 1ns / 1ps

module cordic_rotator #(
    parameter int WIDTH = 19,
    parameter int SHIFT_WIDTH = 3
) (
    input logic DIR,
    input logic HYPERBOLIC,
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

    assign DOUT_X = (DIR ^ HYPERBOLIC) ? DIN_X - SHIFTED_Y : DIN_X + SHIFTED_Y;
    assign DOUT_Y = DIR ? DIN_Y + SHIFTED_X : DIN_Y - SHIFTED_X;

endmodule
