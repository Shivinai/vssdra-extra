`timescale 1ns / 1ps

// Регистры (байтовые смещения):
//  0x000 VERSION (R)     0x004 ID (R)          0x008 MAGIC (R) "EQLZ"
//  0x00C CTRL: [0] enable, [1] bypass
//  0x010 GAIN_LOW Q2.14  0x014 GAIN_HIGH Q2.14
//  0x018 COMMIT: запись применяет LUT и усиления; чтение: [0] ещё не применено
//  0x01C TAPS (R)        0x020 SAMPLE_CNT (R)
//  0x100.. LUT_LOW  [16 слов на секцию]
//  0x200.. LUT_HIGH [16 слов на секцию]
module eq_up_wrapper #(
    parameter integer ID = 0,
    // Длина фильтра: 5 * SECTIONS отводов, допустимо 1..4.
    // Меняется здесь или в настройках модуля на block design.
    parameter integer SECTIONS = 1      // 5 отводов
 // parameter integer SECTIONS = 4      // 20 отводов
)(
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 s_axi_aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axi:s_axis:m_axis, ASSOCIATED_RESET s_axi_aresetn" *)
    input s_axi_aclk,
    input s_axi_aresetn,
    input s_axi_awvalid,
    input [9:0] s_axi_awaddr,
    input [2:0] s_axi_awprot,
    output s_axi_awready,

    input s_axi_wvalid,
    input [31:0] s_axi_wdata,
    input [3:0] s_axi_wstrb,
    output s_axi_wready,

    output s_axi_bvalid,
    output [1:0] s_axi_bresp,
    input s_axi_bready,

    input s_axi_arvalid,
    input [9:0] s_axi_araddr,
    input [2:0] s_axi_arprot,
    output s_axi_arready,

    output s_axi_rvalid,
    output [1:0] s_axi_rresp,
    output [31:0] s_axi_rdata,
    input s_axi_rready,

    input [15:0] s_axis_tdata,
    input s_axis_tvalid,
    input s_axis_tlast,
    output s_axis_tready,

    output [15:0] m_axis_tdata,
    output m_axis_tvalid,
    input m_axis_tready,
    output m_axis_tlast
);
    localparam [31:0] CORE_VERSION = {16'h0000, 8'h00, 8'h01};
    localparam [31:0] CORE_MAGIC = 32'h45514C5A;
    localparam integer LUT_WORDS = 16 * SECTIONS;
    localparam [31:0] TAPS = 5 * SECTIONS;

    wire up_clk = s_axi_aclk;
    wire up_rreq_s;
    wire up_wreq_s;
    wire [7:0] up_raddr_s;
    wire [7:0] up_waddr_s;
    wire [31:0] up_wdata_s;
    reg up_wack = 0;
    reg up_rack = 0;
    reg [31:0] up_rdata = 0;

    reg r_enable = 0;
    reg r_bypass = 0;
    reg r_pending = 0;
    reg [15:0] r_gain_low = 16'd16384;
    reg [15:0] r_gain_high = 16'd16384;
    reg [31:0] r_count = 0;

    // теневые регистры пишет процессор, активные читает фильтр
    reg [LUT_WORDS*16-1:0] shadow_low = 0;
    reg [LUT_WORDS*16-1:0] shadow_high = 0;
    reg [LUT_WORDS*16-1:0] act_low = 0;
    reg [LUT_WORDS*16-1:0] act_high = 0;
    reg [15:0] act_gain_low = 16'd16384;
    reg [15:0] act_gain_high = 16'd16384;

    wire core_busy;

    wire [7:0] w_low_idx  = up_waddr_s - 8'h40;
    wire [7:0] w_high_idx = up_waddr_s - 8'h80;
    wire [7:0] r_low_idx  = up_raddr_s - 8'h40;
    wire [7:0] r_high_idx = up_raddr_s - 8'h80;

    up_axi #(.AXI_ADDRESS_WIDTH(10)) u_up_axi (
        .up_rstn(s_axi_aresetn),
        .up_clk(up_clk),
        .up_axi_awvalid(s_axi_awvalid),
        .up_axi_awaddr(s_axi_awaddr),
        .up_axi_awready(s_axi_awready),
        .up_axi_wvalid(s_axi_wvalid),
        .up_axi_wdata(s_axi_wdata),
        .up_axi_wstrb(s_axi_wstrb),
        .up_axi_wready(s_axi_wready),
        .up_axi_bvalid(s_axi_bvalid),
        .up_axi_bresp(s_axi_bresp),
        .up_axi_bready(s_axi_bready),
        .up_axi_arvalid(s_axi_arvalid),
        .up_axi_araddr(s_axi_araddr),
        .up_axi_arready(s_axi_arready),
        .up_axi_rvalid(s_axi_rvalid),
        .up_axi_rresp(s_axi_rresp),
        .up_axi_rdata(s_axi_rdata),
        .up_axi_rready(s_axi_rready),
        .up_wreq(up_wreq_s),
        .up_waddr(up_waddr_s),
        .up_wdata(up_wdata_s),
        .up_wack(up_wack),
        .up_rreq(up_rreq_s),
        .up_raddr(up_raddr_s),
        .up_rdata(up_rdata),
        .up_rack(up_rack)
    );

    always @(posedge up_clk) begin
        if (!s_axi_aresetn) begin
            up_wack <= 0;
            r_enable <= 0;
            r_bypass <= 0;
            r_pending <= 0;
            r_gain_low <= 16'd16384;
            r_gain_high <= 16'd16384;
            shadow_low <= 0;
            shadow_high <= 0;
            act_low <= 0;
            act_high <= 0;
            act_gain_low <= 16'd16384;
            act_gain_high <= 16'd16384;
        end else begin
            up_wack <= up_wreq_s;

            // коэффициенты меняются только между отсчётами
            if (r_pending && !core_busy) begin
                act_low <= shadow_low;
                act_high <= shadow_high;
                act_gain_low <= r_gain_low;
                act_gain_high <= r_gain_high;
                r_pending <= 0;
            end

            if (up_wreq_s) begin
                case (up_waddr_s)
                    8'h03: {r_bypass, r_enable} <= up_wdata_s[1:0];
                    8'h04: r_gain_low <= up_wdata_s[15:0];
                    8'h05: r_gain_high <= up_wdata_s[15:0];
                    8'h06: r_pending <= 1'b1;
                    default: ;
                endcase

                if (up_waddr_s >= 8'h40 && w_low_idx < LUT_WORDS)
                    shadow_low[w_low_idx*16 +: 16] <= up_wdata_s[15:0];
                if (up_waddr_s >= 8'h80 && w_high_idx < LUT_WORDS)
                    shadow_high[w_high_idx*16 +: 16] <= up_wdata_s[15:0];
            end
        end
    end

    always @(posedge up_clk) begin
        if (!s_axi_aresetn) begin
            up_rack <= 0;
            up_rdata <= 0;
        end else begin
            up_rack <= up_rreq_s;

            if (up_rreq_s) begin
                case (up_raddr_s)
                    8'h00: up_rdata <= CORE_VERSION;
                    8'h01: up_rdata <= ID;
                    8'h02: up_rdata <= CORE_MAGIC;
                    8'h03: up_rdata <= {30'd0, r_bypass, r_enable};
                    8'h04: up_rdata <= {16'd0, r_gain_low};
                    8'h05: up_rdata <= {16'd0, r_gain_high};
                    8'h06: up_rdata <= {31'd0, r_pending};
                    8'h07: up_rdata <= TAPS;
                    8'h08: up_rdata <= r_count;
                    default: begin
                        if (up_raddr_s >= 8'h40 && r_low_idx < LUT_WORDS)
                            up_rdata <= {16'd0, shadow_low[r_low_idx*16 +: 16]};
                        else if (up_raddr_s >= 8'h80 && r_high_idx < LUT_WORDS)
                            up_rdata <= {16'd0, shadow_high[r_high_idx*16 +: 16]};
                        else
                            up_rdata <= 0;
                    end
                endcase
            end else up_rdata <= 0;
        end
    end

    always @(posedge up_clk) begin
        if (!s_axi_aresetn) r_count <= 0;
        else if (s_axis_tvalid && s_axis_tready) r_count <= r_count + 1;
    end

    equ_axis #(.SECTIONS(SECTIONS)) u_equ_axis (
        .clk(up_clk),
        .resetn(s_axi_aresetn),
        .enable(r_enable),
        .bypass(r_bypass),
        .gain_low(act_gain_low),
        .gain_high(act_gain_high),
        .lut_low_flat(act_low),
        .lut_high_flat(act_high),
        .busy(core_busy),
        .s_axis_tdata(s_axis_tdata),
        .s_axis_tvalid(s_axis_tvalid),
        .s_axis_tlast(s_axis_tlast),
        .s_axis_tready(s_axis_tready),
        .m_axis_tdata(m_axis_tdata),
        .m_axis_tvalid(m_axis_tvalid),
        .m_axis_tlast(m_axis_tlast),
        .m_axis_tready(m_axis_tready)
    );

endmodule
