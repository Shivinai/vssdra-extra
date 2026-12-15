`timescale 1ns / 1ps

module cordic_register #(
    parameter int WIDTH = 16
) (
    input logic CLK,
    input logic RESET,
    input logic ENABLE,
    input logic signed [WIDTH-1:0] DIN,
    output logic signed [WIDTH-1:0] DOUT
);

    always_ff @(posedge CLK) begin
        if (RESET) begin
            DOUT <= '0;
        end else if (ENABLE) begin
            DOUT <= DIN;
        end
    end

endmodule
