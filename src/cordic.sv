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
    input logic [1:0] MODE,
    input logic signed [WIDTH-1:0] DIN_X,
    input logic signed [WIDTH-1:0] DIN_Y,
    output logic READY,
    output logic DONE,
    output logic signed [15:0] DOUT_X,
    output logic signed [15:0] DOUT_Y
);
    localparam int INT_WIDTH = WIDTH + 2 + GUARD;
    localparam int CNT_W = 4;
    localparam logic [1:0] POLAR = 2'b01;
    localparam logic [1:0] LN = 2'b10;
    localparam logic signed [INT_WIDTH-1:0] ONE = 16384;
    localparam logic signed [18:0] LN2 = 22713;
    localparam logic signed [18:0] ATAN [0:11] = '{
        16384, 9672, 5110, 2594, 1302, 652, 326, 163, 81, 41, 20, 10
    };
    localparam logic signed [18:0] TWO_ATANH [1:12] = '{
        35999, 16739, 8235, 4101, 2049, 1024, 512, 256, 128, 64, 32, 16
    };

    logic [1:0] OP;
    logic INVALID;
    logic NORMALIZE;
    logic NORMALIZED;
    logic LAST_STEP;
    logic DIR;
    logic [CNT_W-1:0] SHIFT;
    logic signed [18:0] ANGLE;
    logic signed [18:0] REG_Z;
    logic signed [18:0] MUX_Z;
    logic signed [INT_WIDTH-1:0] RADIUS;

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
    logic signed [15:0] SCALE_OUT;

    assign EXT_X = INT_WIDTH'(DIN_X) <<< GUARD;
    assign EXT_Y = INT_WIDTH'(DIN_Y) <<< GUARD;

    assign RADIUS = INT_WIDTH'($unsigned(DIN_X)) <<< GUARD;
    assign NORMALIZED = REG_X >= ONE && REG_X < (ONE <<< 1);
    assign SCALE_IN = SCALE_SEL ? REG_Y : REG_X;

    always_ff @(posedge CLK) begin
        if (RESET) begin
            OP <= '0;
            INVALID <= 1'b0;
        end else if (LOAD) begin
            OP <= MODE;
            INVALID <= (DIN_X <= 0);
        end
    end

    always_comb begin
        SHIFT = COUNTER;
        ANGLE = '0;

        case (OP)
            POLAR: begin
                DIR = REG_Z >= 0;
                ANGLE = ATAN[SHIFT];
                LAST_STEP = COUNTER == 11;
            end

            LN: begin
                SHIFT = COUNTER < 4 ? COUNTER + 1'b1 : COUNTER;
                DIR = REG_Y < 0;
                ANGLE = TWO_ATANH[SHIFT];
                LAST_STEP = COUNTER == 12;
            end

            default: begin
                DIR = SIGMA[$clog2(ITERATIONS)'(COUNTER)];
                LAST_STEP = COUNTER == CNT_W'(ITERATIONS - 1);
            end
        endcase
    end

    always_comb begin
        MUX_X = ROT_X;
        MUX_Y = ROT_Y;
        MUX_Z = DIR ? REG_Z - ANGLE : REG_Z + ANGLE;

        if (LOAD) begin
            MUX_Z = '0;
            case (MODE)
                POLAR: begin
                    MUX_X = RADIUS;
                    MUX_Y = '0;
                    MUX_Z = 19'(DIN_Y) <<< 3;
                    if (DIN_Y > 4096) begin
                        MUX_X = -RADIUS;
                        MUX_Z = (19'(DIN_Y) <<< 3) - 65536;
                    end else if (DIN_Y < -4096) begin
                        MUX_X = -RADIUS;
                        MUX_Z = (19'(DIN_Y) <<< 3) + 65536;
                    end
                end

                LN: begin
                    MUX_X = DIN_X > 0 ? INT_WIDTH'(DIN_X) <<< 5 : ONE;
                    MUX_Y = '0;
                end

                default: begin
                    MUX_X = -EXT_Y;
                    MUX_Y = EXT_X;
                end
            endcase
        end else if (NORMALIZE) begin
            MUX_Y = '0;
            if (REG_X < ONE) begin
                MUX_X = REG_X <<< 1;
                MUX_Z = REG_Z - LN2;
            end else if (REG_X >= (ONE <<< 1)) begin
                MUX_X = REG_X >>> 1;
                MUX_Z = REG_Z + LN2;
            end else begin
                MUX_X = REG_X + ONE;
                MUX_Y = REG_X - ONE;
                MUX_Z = REG_Z;
            end
        end else if (OP == LN && REG_Y == 0) begin
            MUX_X = REG_X;
            MUX_Y = REG_Y;
            MUX_Z = REG_Z;
        end
    end

    cordic_control #(
        .CNT_W(CNT_W)
    ) u_cordic_control (
        .CLK (CLK),
        .RESET (RESET),
        .START (START),
        .LOG_START (MODE == LN),
        .NORMALIZED (NORMALIZED),
        .LAST_STEP (LAST_STEP),
        .NORMALIZE (NORMALIZE),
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

    cordic_register #(
        .WIDTH(19)
    ) u_register_z (
        .CLK (CLK),
        .RESET (RESET),
        .ENABLE (REG_WRITE),
        .DIN (MUX_Z),
        .DOUT (REG_Z)
    );

    cordic_rotator #(
        .WIDTH(INT_WIDTH),
        .SHIFT_WIDTH(CNT_W)
    ) u_rotator (
        .DIR (DIR),
        .HYPERBOLIC (OP == LN),
        .SHIFT (SHIFT),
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
        .POLAR (OP == POLAR),
        .DIN (SCALE_IN),
        .DOUT (SCALE_OUT)
    );

    always_ff @(posedge CLK) begin
        if (RESET) begin
            DOUT_X <= '0;
            DOUT_Y <= '0;
        end else if (WRITE_X) begin
            if (OP == LN) begin
                DOUT_X <= INVALID ? '0 : REG_Z[18:3];
                DOUT_Y <= {15'b0, INVALID};
            end else begin
                DOUT_X <= SCALE_OUT;
            end
        end else if (WRITE_Y && OP != LN) begin
            DOUT_Y <= SCALE_OUT;
        end
    end

endmodule
