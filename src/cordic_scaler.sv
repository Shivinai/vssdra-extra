`timescale 1ns / 1ps

module cordic_scaler #(
    parameter int WIDTH = 14,
    parameter int INT_WIDTH = 19,
    parameter int GUARD = 3
) (
    input logic POLAR,
    input logic signed [INT_WIDTH-1:0] DIN,
    output logic signed [15:0] DOUT
);
    localparam int FRAC = 13;
    localparam int FULL_WIDTH = INT_WIDTH + FRAC;
    localparam int SHIFT = FRAC + GUARD;

    localparam logic signed [FULL_WIDTH-1:0] ONE = FULL_WIDTH'(1);
    localparam logic signed [FULL_WIDTH-1:0] MAX_V = (ONE <<< (WIDTH-1)) - ONE;
    localparam logic signed [FULL_WIDTH-1:0] MIN_V = -(ONE <<< (WIDTH-1));
    localparam logic signed [FULL_WIDTH-1:0] HALF = ONE <<< (SHIFT-1);

    logic signed [FULL_WIDTH-1:0] EXTENDED;
    logic signed [FULL_WIDTH-1:0] PRODUCT;
    logic signed [FULL_WIDTH-1:0] ROUNDED;
    logic signed [FULL_WIDTH-1:0] SHIFTED;

    assign EXTENDED = FULL_WIDTH'(DIN) <<< FRAC;

    assign PRODUCT = (EXTENDED >>> 1) + (EXTENDED >>> 3) - (EXTENDED >>> 6) - (EXTENDED >>> 9) - (EXTENDED >>> 13);

    assign ROUNDED = PRODUCT + HALF;
    assign SHIFTED = ROUNDED >>> SHIFT;

    always_comb begin
        if (POLAR) begin
            DOUT = SHIFTED[15:0];
        end else if (SHIFTED > MAX_V) begin
            DOUT = MAX_V[15:0];
        end else if (SHIFTED < MIN_V) begin
            DOUT = MIN_V[15:0];
        end else begin
            DOUT = SHIFTED[15:0];
        end
    end

endmodule
