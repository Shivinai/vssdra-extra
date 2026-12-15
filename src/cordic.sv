`timescale 1ns / 1ps

module cordic #(
    parameter int WIDTH = 14,
    parameter int ITERATIONS = 7,
    parameter logic [ITERATIONS-1:0] SIGMA = 7'b1101001,
    parameter int GUARD = 3
) (
    input logic CLK,
    input logic RESET,
    input logic START,
    input logic signed [WIDTH-1:0] DIN_X,
    input logic signed [WIDTH-1:0] DIN_Y,
    output logic READY,
    output logic DONE,
    output logic signed [WIDTH-1:0] DOUT_X,
    output logic signed [WIDTH-1:0] DOUT_Y
);
    localparam int INT_WIDTH = WIDTH + 2 + GUARD;
    localparam int CNT_W = $clog2(ITERATIONS);

    logic LOAD;
    logic REG_WRITE;
    logic SCALE_SEL;
    logic WRITE_X;
    logic WRITE_Y;
    logic [CNT_W-1:0] COUNTER;

    logic signed [INT_WIDTH-1:0] EXT_X;
    logic signed [INT_WIDTH-1:0] EXT_Y;
    logic signed [INT_WIDTH-1:0] MUX_X;
    logic signed [INT_WIDTH-1:0] MUX_Y;
    logic signed [INT_WIDTH-1:0] REG_X;
    logic signed [INT_WIDTH-1:0] REG_Y;
    logic signed [INT_WIDTH-1:0] ROT_X;
    logic signed [INT_WIDTH-1:0] ROT_Y;
    logic signed [INT_WIDTH-1:0] SCALE_IN;
    logic signed [WIDTH-1:0] SCALE_OUT;

    assign EXT_X = INT_WIDTH'(DIN_X) <<< GUARD;
    assign EXT_Y = INT_WIDTH'(DIN_Y) <<< GUARD;

    assign MUX_X = LOAD ? -EXT_Y : ROT_X;
    assign MUX_Y = LOAD ? EXT_X : ROT_Y;

    assign SCALE_IN = SCALE_SEL ? REG_Y : REG_X;

    cordic_control #(
        .ITERATIONS(ITERATIONS)
    ) u_cordic_control (
        .CLK (CLK),
        .RESET (RESET),
        .START (START),
        .READY (READY),
        .LOAD (LOAD),
        .REG_WRITE (REG_WRITE),
        .SCALE_SEL (SCALE_SEL),
        .WRITE_X (WRITE_X),
        .WRITE_Y (WRITE_Y),
        .DONE (DONE),
        .COUNTER (COUNTER)
    );

    cordic_register #(
        .WIDTH(INT_WIDTH)
    ) u_register_x (
        .CLK (CLK),
        .RESET (RESET),
        .ENABLE (REG_WRITE),
        .DIN (MUX_X),
        .DOUT (REG_X)
    );

    cordic_register #(
        .WIDTH(INT_WIDTH)
    ) u_register_y (
        .CLK (CLK),
        .RESET (RESET),
        .ENABLE (REG_WRITE),
        .DIN (MUX_Y),
        .DOUT (REG_Y)
    );

    cordic_rotator #(
        .WIDTH(INT_WIDTH),
        .SHIFT_WIDTH(CNT_W)
    ) u_rotator (
        .DIR (SIGMA[COUNTER]),
        .SHIFT (COUNTER),
        .DIN_X (REG_X),
        .DIN_Y (REG_Y),
        .DOUT_X (ROT_X),
        .DOUT_Y (ROT_Y)
    );

    cordic_scaler #(
        .WIDTH(WIDTH),
        .INT_WIDTH(INT_WIDTH),
        .GUARD(GUARD)
    ) u_scaler (
        .DIN (SCALE_IN),
        .DOUT (SCALE_OUT)
    );

    cordic_register #(
        .WIDTH(WIDTH)
    ) u_register_out_x (
        .CLK (CLK),
        .RESET (RESET),
        .ENABLE (WRITE_X),
        .DIN (SCALE_OUT),
        .DOUT (DOUT_X)
    );

    cordic_register #(
        .WIDTH(WIDTH)
    ) u_register_out_y (
        .CLK (CLK),
        .RESET (RESET),
        .ENABLE (WRITE_Y),
        .DIN (SCALE_OUT),
        .DOUT (DOUT_Y)
    );

endmodule
