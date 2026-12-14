`timescale 1ns / 1ps

// Из кадров I2S Receiver берёт левый канал и отдаёт 16 бит.
module i2s_to_mono (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axis:m_axis, ASSOCIATED_RESET aresetn" *)
    input wire aclk,
    input wire aresetn,

    input wire [31:0] s_axis_tdata,
    input wire [2:0] s_axis_tid,
    input wire s_axis_tvalid,
    output wire s_axis_tready,

    output wire [15:0] m_axis_tdata,
    output wire m_axis_tvalid,
    output wire m_axis_tlast,
    input wire m_axis_tready
);
    wire left = (s_axis_tid == 3'd0);

    assign m_axis_tdata  = s_axis_tdata[27:12];   // старшие 16 бит из 24
    assign m_axis_tvalid = s_axis_tvalid & left & aresetn;
    assign m_axis_tlast  = 1'b0;
    assign s_axis_tready = aresetn & (left ? m_axis_tready : 1'b1);
endmodule
