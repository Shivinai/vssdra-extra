`timescale 1ns / 1ps

module i2s_rx_mono (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF m_axis, ASSOCIATED_RESET aresetn" *)
    input wire aclk,
    input wire aresetn,

    input wire bclk,
    input wire lrclk,
    input wire sdata,

    output wire [15:0] m_axis_tdata,
    output wire m_axis_tvalid,
    output wire m_axis_tlast,
    input wire m_axis_tready
);
    (* ASYNC_REG = "TRUE" *) reg [1:0] bclk_sync = 2'b00;
    (* ASYNC_REG = "TRUE" *) reg [1:0] lr_sync = 2'b00;
    (* ASYNC_REG = "TRUE" *) reg [1:0] sd_sync = 2'b00;
    reg bclk_prev = 1'b0;
    reg lr_prev = 1'b0;

    reg [15:0] shift = 16'd0;
    reg [4:0] count = 5'd0;
    reg capturing = 1'b0;

    reg [15:0] data = 16'd0;
    reg valid = 1'b0;

    wire bclk_rise = bclk_sync[1] & ~bclk_prev;

    assign m_axis_tdata = data;
    assign m_axis_tvalid = valid;
    assign m_axis_tlast = 1'b0;

    always @(posedge aclk) begin
        bclk_sync <= {bclk_sync[0], bclk};
        lr_sync <= {lr_sync[0], lrclk};
        sd_sync <= {sd_sync[0], sdata};
        bclk_prev <= bclk_sync[1];

        if (!aresetn) begin
            lr_prev <= 1'b0;
            shift <= 16'd0;
            count <= 5'd0;
            capturing <= 1'b0;
            data <= 16'd0;
            valid <= 1'b0;
        end else begin
            if (valid && m_axis_tready) valid <= 1'b0;

            if (bclk_rise) begin
                lr_prev <= lr_sync[1];
                if (lr_sync[1] != lr_prev) begin
                    count <= 5'd0;
                    capturing <= ~lr_sync[1];
                end else if (capturing) begin
                    shift <= {shift[14:0], sd_sync[1]};
                    count <= count + 5'd1;
                    if (count == 5'd15) begin
                        data <= {shift[14:0], sd_sync[1]};
                        valid <= 1'b1;
                        capturing <= 1'b0;
                    end
                end
            end
        end
    end
endmodule
