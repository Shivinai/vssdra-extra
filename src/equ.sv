`timescale 1ns / 1ps

// Двухполосный эквалайзер. Фильтр каждой полосы набран из SECTIONS
// последовательных 5-отводных DA-секций: 5 * SECTIONS отводов.
module equ #(
    parameter int SECTIONS = 1
) (
    input  logic clk,
    input  logic reset,
    input  logic start,
    input  logic [15:0] data_in,

    input  logic [15:0] lut_low  [0:SECTIONS-1][0:15],
    input  logic [15:0] lut_high [0:SECTIONS-1][0:15],

    input  logic signed [15:0] gain_low,     // Q2.14
    input  logic signed [15:0] gain_high,    // Q2.14

    output logic signed [15:0] sample_out,
    output logic sample_valid
);

    logic signed [34:0] low_result  [0:SECTIONS-1];
    logic signed [34:0] high_result [0:SECTIONS-1];
    logic [SECTIONS-1:0] low_valid;
    logic [SECTIONS-1:0] high_valid;

    logic [15:0] low_chain  [0:SECTIONS];
    logic [15:0] high_chain [0:SECTIONS];

    assign low_chain[0]  = data_in;
    assign high_chain[0] = data_in;

    genvar s;
    generate
        for (s = 0; s < SECTIONS; s = s + 1) begin : section
            DA_FIR u_da_low (
                .clk           (clk),
                .reset         (reset),
                .start         (start),
                .data_in       (low_chain[s]),
                .lut           (lut_low[s]),
                .sample_result (low_result[s]),
                .sample_valid  (low_valid[s]),
                .data_out      (low_chain[s+1])
            );

            DA_FIR u_da_high (
                .clk           (clk),
                .reset         (reset),
                .start         (start),
                .data_in       (high_chain[s]),
                .lut           (lut_high[s]),
                .sample_result (high_result[s]),
                .sample_valid  (high_valid[s]),
                .data_out      (high_chain[s+1])
            );
        end
    endgenerate

    logic signed [34:0] low_total;
    logic signed [34:0] high_total;

    always_comb begin
        low_total  = '0;
        high_total = '0;
        for (int k = 0; k < SECTIONS; k++) begin
            low_total  += low_result[k];
            high_total += high_result[k];
        end
    end

    // Конвейер: сумма секций -> умножение -> насыщение
    logic signed [34:0] low_sum;
    logic signed [34:0] high_sum;
    logic signed [50:0] low_scaled;
    logic signed [50:0] high_scaled;
    logic sum_valid;

    always_ff @(posedge clk) begin
        if (reset) begin
            low_sum      <= '0;
            high_sum     <= '0;
            low_scaled   <= '0;
            high_scaled  <= '0;
            sum_valid    <= 1'b0;
            sample_valid <= 1'b0;
        end else begin
            sum_valid    <= low_valid[0] && high_valid[0];
            sample_valid <= sum_valid;
            if (low_valid[0]) begin
                low_sum  <= low_total;
                high_sum <= high_total;
            end
            if (sum_valid) begin
                low_scaled  <= low_sum  * gain_low;
                high_scaled <= high_sum * gain_high;
            end
        end
    end

    logic signed [51:0] sum_scaled;
    logic signed [51:0] result;

    always_comb begin
        sum_scaled =
            {low_scaled[50], low_scaled} +
            {high_scaled[50], high_scaled};

        // DA даёт 2*sum(h*x); h в LUT в Q14, gain в Q2.14: 1 + 14 + 14 = 29
        result = sum_scaled >>> 29;

        if (result > 52'sd32767)
            sample_out = 16'sh7FFF;
        else if (result < -52'sd32768)
            sample_out = 16'sh8000;
        else
            sample_out = result[15:0];
    end

endmodule
