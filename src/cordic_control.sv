`timescale 1ns / 1ps

module cordic_control #(
    parameter int ITERATIONS = 7,
    parameter int CNT_W = $clog2(ITERATIONS)
) (
    input logic CLK,
    input logic RESET,
    input logic START,
    
    output logic READY,
    output logic LOAD,
    output logic REG_WRITE,
    output logic SCALE_SEL,
    output logic WRITE_X,
    output logic WRITE_Y,
    output logic DONE,
    output logic [CNT_W-1:0] COUNTER
);

    typedef enum logic [2:0] {
        IDLE,
        WORK,
        SCALE_X,
        SCALE_Y,
        FINISH
    } STATE_T;

    STATE_T STATE, NEXT_STATE;

    always_ff @(posedge CLK) begin
        if (RESET) begin
            STATE <= IDLE;
            COUNTER <= '0;
        end else begin
            STATE <= NEXT_STATE;
            if (STATE == WORK) begin
                COUNTER <= COUNTER + 1'b1;
            end else begin
                COUNTER <= '0;
            end
        end
    end

    always_comb begin
        NEXT_STATE = STATE;
        READY = 1'b0;
        LOAD = 1'b0;
        REG_WRITE = 1'b0;
        SCALE_SEL = 1'b0;
        WRITE_X = 1'b0;
        WRITE_Y = 1'b0;
        DONE = 1'b0;

        case (STATE)
            IDLE: begin
                READY = 1'b1;
                if (START) begin
                    LOAD = 1'b1;
                    REG_WRITE = 1'b1;
                    NEXT_STATE = WORK;
                end
            end

            WORK: begin
                REG_WRITE = 1'b1;
                if (COUNTER == CNT_W'(ITERATIONS - 1)) begin
                    NEXT_STATE = SCALE_X;
                end
            end

            SCALE_X: begin
                WRITE_X = 1'b1;
                NEXT_STATE = SCALE_Y;
            end

            SCALE_Y: begin
                SCALE_SEL = 1'b1;
                WRITE_Y = 1'b1;
                NEXT_STATE = FINISH;
            end

            FINISH: begin
                DONE = 1'b1;
                NEXT_STATE = IDLE;
            end

            default: NEXT_STATE = IDLE;
        endcase
    end

endmodule
