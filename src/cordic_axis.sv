`timescale 1ns / 1ps

module cordic_axis #(
    parameter int WIDTH = 14
) (
    input logic ACLK,
    input logic ARESETN,

    input logic [31:0] S_AXIS_TDATA,
    input logic S_AXIS_TVALID,
    input logic S_AXIS_TLAST,
    output logic S_AXIS_TREADY,

    output logic [31:0] M_AXIS_TDATA,
    output logic M_AXIS_TVALID,
    output logic M_AXIS_TLAST,
    input logic M_AXIS_TREADY
);
    logic RESET;
    logic START;
    logic CORE_READY;
    logic CORE_DONE;
    logic OUT_FREE;
    logic LAST_REG;

    logic signed [15:0] DOUT_X;
    logic signed [15:0] DOUT_Y;

    assign RESET = !ARESETN;
    assign OUT_FREE = !M_AXIS_TVALID || M_AXIS_TREADY;
    assign S_AXIS_TREADY = ARESETN && CORE_READY && OUT_FREE;
    assign START = S_AXIS_TVALID && S_AXIS_TREADY;

    cordic #(
        .WIDTH(WIDTH)
    ) u_cordic (
        .CLK (ACLK),
        .RESET (RESET),
        .START (START),
        .MODE (S_AXIS_TDATA[31:30]),
        .DIN_X (S_AXIS_TDATA[WIDTH-1:0]),
        .DIN_Y (S_AXIS_TDATA[16 +: WIDTH]),
        .READY (CORE_READY),
        .DONE (CORE_DONE),
        .DOUT_X (DOUT_X),
        .DOUT_Y (DOUT_Y)
    );

    always_ff @(posedge ACLK) begin
        if (RESET) begin
            M_AXIS_TVALID <= 1'b0;
            M_AXIS_TLAST <= 1'b0;
            LAST_REG <= 1'b0;
        end else begin
            if (START) begin
                LAST_REG <= S_AXIS_TLAST;
            end

            if (M_AXIS_TVALID && M_AXIS_TREADY) begin
                M_AXIS_TVALID <= 1'b0;
            end

            if (CORE_DONE) begin
                M_AXIS_TVALID <= 1'b1;
                M_AXIS_TLAST <= LAST_REG;
            end
        end
    end

    assign M_AXIS_TDATA = {DOUT_Y, DOUT_X};

endmodule
