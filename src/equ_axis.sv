`timescale 1ns / 1ps

// AXI-Stream оболочка эквалайзера. LUT приходят плоскими шинами,
// потому что топ на Verilog не может подключить массивы SystemVerilog.
module equ_axis #(
    parameter int SECTIONS = 1
) (
    input  logic clk,
    input  logic resetn,

    input  logic enable,     // 0: сброс фильтра, на выход идут нули
    input  logic bypass,     // 1: вход копируется на выход

    input  logic signed [15:0] gain_low,
    input  logic signed [15:0] gain_high,
    input  logic [SECTIONS*256-1:0] lut_low_flat,
    input  logic [SECTIONS*256-1:0] lut_high_flat,

    output logic busy,

    input  logic [15:0] s_axis_tdata,
    input  logic        s_axis_tvalid,
    input  logic        s_axis_tlast,
    output logic        s_axis_tready,

    output logic [15:0] m_axis_tdata,
    output logic        m_axis_tvalid,
    output logic        m_axis_tlast,
    input  logic        m_axis_tready
);
    logic [15:0] lut_low  [0:SECTIONS-1][0:15];
    logic [15:0] lut_high [0:SECTIONS-1][0:15];

    always_comb begin
        for (int s = 0; s < SECTIONS; s++) begin
            for (int a = 0; a < 16; a++) begin
                lut_low[s][a]  = lut_low_flat [(s*16 + a)*16 +: 16];
                lut_high[s][a] = lut_high_flat[(s*16 + a)*16 +: 16];
            end
        end
    end

    logic        start;
    logic        last_reg;
    logic [15:0] data_reg;
    logic signed [15:0] eq_out;
    logic        eq_valid;

    assign s_axis_tready = resetn && !busy && !m_axis_tvalid;

    always_ff @(posedge clk) begin
        if (!resetn) begin
            busy          <= 1'b0;
            start         <= 1'b0;
            last_reg      <= 1'b0;
            data_reg      <= '0;
            m_axis_tdata  <= '0;
            m_axis_tvalid <= 1'b0;
            m_axis_tlast  <= 1'b0;
        end else begin
            start <= 1'b0;

            if (m_axis_tready) begin
                m_axis_tvalid <= 1'b0;
            end

            if (s_axis_tvalid && s_axis_tready) begin
                if (!enable || bypass) begin
                    m_axis_tdata  <= enable ? s_axis_tdata : 16'd0;
                    m_axis_tlast  <= s_axis_tlast;
                    m_axis_tvalid <= 1'b1;
                end else begin
                    data_reg <= s_axis_tdata;
                    last_reg <= s_axis_tlast;
                    start    <= 1'b1;
                    busy     <= 1'b1;
                end
            end

            if (!enable) begin
                busy  <= 1'b0;
                start <= 1'b0;
            end else if (busy && eq_valid) begin
                m_axis_tdata  <= eq_out;
                m_axis_tlast  <= last_reg;
                m_axis_tvalid <= 1'b1;
                busy          <= 1'b0;
            end
        end
    end

    equ #(
        .SECTIONS(SECTIONS)
    ) u_equ (
        .clk          (clk),
        .reset        (!resetn || !enable),
        .start        (start),
        .data_in      (data_reg),
        .lut_low      (lut_low),
        .lut_high     (lut_high),
        .gain_low     (gain_low),
        .gain_high    (gain_high),
        .sample_out   (eq_out),
        .sample_valid (eq_valid)
    );

endmodule
