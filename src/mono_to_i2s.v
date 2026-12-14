`timescale 1ns / 1ps

// Моно 16 бит -> кадры I2S Transmitter. Один и тот же отсчёт идёт в оба канала.
module mono_to_i2s (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axis:m_axis, ASSOCIATED_RESET aresetn" *)
    input wire aclk,
    input wire aresetn,

    input wire [15:0] s_axis_tdata,
    input wire s_axis_tvalid,
    input wire s_axis_tlast,
    output wire s_axis_tready,

    output wire [31:0] m_axis_tdata,
    output wire [2:0] m_axis_tid,
    output wire m_axis_tvalid,
    input wire m_axis_tready
);
    reg channel;
    reg [7:0] frame;
    reg [15:0] next_sample;   // принят, ждёт своего кадра
    reg next_full;
    reg [15:0] sample;        // текущий кадр, общий для L и R

    wire [3:0] pre = channel ? 4'b0011 : ((frame == 8'd0) ? 4'b0001 : 4'b0010);

    assign m_axis_tdata = {4'b0000, sample, 8'b00000000, pre};
    assign m_axis_tid = {2'b00, channel};
    assign m_axis_tvalid = aresetn;
    assign s_axis_tready = aresetn & ~next_full;

    always @(posedge aclk) begin
        if (!aresetn) begin
            channel <= 1'b0;
            frame <= 8'd0;
            next_sample <= 16'd0;
            next_full <= 1'b0;
            sample <= 16'd0;
        end else begin
            if (s_axis_tvalid && s_axis_tready) begin
                next_sample <= s_axis_tdata;
                next_full <= 1'b1;
            end
            if (m_axis_tvalid && m_axis_tready) begin
                channel <= ~channel;
                if (channel) begin
                    frame <= (frame == 8'd191) ? 8'd0 : frame + 8'd1;
                    if (next_full) begin
                        sample <= next_sample;
                        next_full <= 1'b0;
                    end
                end
            end
        end
    end
endmodule
