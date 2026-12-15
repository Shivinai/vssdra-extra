`timescale 1ns / 1ps

module cordic_axis_wrapper (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axis:m_axis, ASSOCIATED_RESET aresetn" *)
    input wire aclk,
    input wire aresetn,

    input wire [31:0] s_axis_tdata,
    input wire s_axis_tvalid,
    input wire s_axis_tlast,
    output wire s_axis_tready,

    output wire [31:0] m_axis_tdata,
    output wire m_axis_tvalid,
    output wire m_axis_tlast,
    input wire m_axis_tready
);

    cordic_axis #(
        .WIDTH(14)
    ) u_cordic_axis (
        .ACLK (aclk),
        .ARESETN (aresetn),
        .S_AXIS_TDATA (s_axis_tdata),
        .S_AXIS_TVALID (s_axis_tvalid),
        .S_AXIS_TLAST (s_axis_tlast),
        .S_AXIS_TREADY (s_axis_tready),
        .M_AXIS_TDATA (m_axis_tdata),
        .M_AXIS_TVALID (m_axis_tvalid),
        .M_AXIS_TLAST (m_axis_tlast),
        .M_AXIS_TREADY (m_axis_tready)
    );

endmodule
