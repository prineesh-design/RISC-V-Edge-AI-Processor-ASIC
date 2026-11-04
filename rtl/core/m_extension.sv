`timescale 1ns / 1ps
`include "riscv_defines.svh"

module m_extension (
    input  logic        clk,
    input  logic        rst_n,

    input  logic [31:0] operand_a_i,
    input  logic [31:0] operand_b_i,
    input  logic [2:0]  m_op_i,
    input  logic        m_en_i,

    input  logic        start_i,
    output logic        busy_o,
    output logic        done_o,

    output logic [31:0] m_result_o
);

    // ============================================================
    // MULTIPLY FAMILY
    // ============================================================

    logic signed_a;
    logic signed_b;

    logic signed [32:0] op_a_ext;
    logic signed [32:0] op_b_ext;
    logic signed [65:0] mul_product;
    logic [31:0] mul_result;

    always_comb begin
        case (m_op_i)
            `M_OP_MUL: begin
                signed_a = 1'b1;
                signed_b = 1'b1;
            end

            `M_OP_MULH: begin
                signed_a = 1'b1;
                signed_b = 1'b1;
            end

            `M_OP_MULHSU: begin
                signed_a = 1'b1;
                signed_b = 1'b0;
            end

            `M_OP_MULHU: begin
                signed_a = 1'b0;
                signed_b = 1'b0;
            end

            default: begin
                signed_a = 1'b0;
                signed_b = 1'b0;
            end
        endcase

        op_a_ext =
            signed_a
            ? {operand_a_i[31], operand_a_i}
            : {1'b0, operand_a_i};

        op_b_ext =
            signed_b
            ? {operand_b_i[31], operand_b_i}
            : {1'b0, operand_b_i};

        mul_product = op_a_ext * op_b_ext;

        if (m_op_i == `M_OP_MUL)
            mul_result = mul_product[31:0];
        else
            mul_result = mul_product[63:32];
    end


    // ============================================================
    // ITERATIVE DIVIDER
    // ============================================================

    logic        div_busy_q;
    logic        div_done_q;
    logic [31:0] div_result_q;

    logic [31:0] dividend_q;
    logic [31:0] divisor_q;
    logic [31:0] quotient_q;
    logic [32:0] remainder_q;

    logic [5:0] div_count_q;

    logic div_is_signed_q;
    logic div_is_rem_q;
    logic quotient_neg_q;
    logic remainder_neg_q;

    logic [32:0] remainder_shifted;
    logic [31:0] dividend_next;
    logic [31:0] quotient_next;
    logic [32:0] remainder_next;

    logic signed_overflow;

    assign busy_o = div_busy_q;
    assign done_o = div_done_q;

    assign signed_overflow =
        (operand_a_i == 32'h8000_0000) &&
        (operand_b_i == 32'hFFFF_FFFF);


    // ============================================================
    // One restoring-division iteration
    // ============================================================

    always_comb begin

        remainder_shifted = {
            remainder_q[31:0],
            dividend_q[31]
        };

        dividend_next = {
            dividend_q[30:0],
            1'b0
        };

        quotient_next = {
            quotient_q[30:0],
            1'b0
        };

        remainder_next = remainder_shifted;

        if (remainder_shifted >= {1'b0, divisor_q}) begin

            remainder_next =
                remainder_shifted -
                {1'b0, divisor_q};

            quotient_next[0] = 1'b1;

        end
    end


    // ============================================================
    // Divider sequential logic
    // ============================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            div_busy_q      <= 1'b0;
            div_done_q      <= 1'b0;
            div_result_q    <= 32'b0;

            dividend_q      <= 32'b0;
            divisor_q       <= 32'b0;
            quotient_q      <= 32'b0;
            remainder_q     <= 33'b0;

            div_count_q     <= 6'b0;

            div_is_signed_q <= 1'b0;
            div_is_rem_q    <= 1'b0;

            quotient_neg_q  <= 1'b0;
            remainder_neg_q <= 1'b0;

        end
        else begin

            // done is a one-cycle pulse
            div_done_q <= 1'b0;


            // ====================================================
            // Start DIV / REM
            // ====================================================

            if (start_i &&
                m_en_i &&
                m_op_i[2] &&
                !div_busy_q) begin

                div_is_signed_q <=
                    (m_op_i == `M_OP_DIV) ||
                    (m_op_i == `M_OP_REM);

                div_is_rem_q <=
                    (m_op_i == `M_OP_REM) ||
                    (m_op_i == `M_OP_REMU);

                quotient_neg_q <=
                    ((m_op_i == `M_OP_DIV) ||
                     (m_op_i == `M_OP_REM)) &&
                    (operand_a_i[31] ^ operand_b_i[31]);

                remainder_neg_q <=
                    ((m_op_i == `M_OP_DIV) ||
                     (m_op_i == `M_OP_REM)) &&
                    operand_a_i[31];

                dividend_q  <= operand_a_i;
                divisor_q   <= operand_b_i;
                quotient_q  <= 32'b0;
                remainder_q <= 33'b0;
                div_count_q <= 6'd0;


                // =================================================
                // Divide by zero
                // =================================================

                if (operand_b_i == 32'b0) begin

                    if ((m_op_i == `M_OP_REM) ||
                        (m_op_i == `M_OP_REMU))
                        div_result_q <= operand_a_i;
                    else
                        div_result_q <= 32'hFFFF_FFFF;

                    div_busy_q <= 1'b0;
                    div_done_q <= 1'b1;

                end


                // =================================================
                // Signed overflow:
                //
                // 0x80000000 / 0xffffffff
                // =================================================

                else if (signed_overflow &&
                         ((m_op_i == `M_OP_DIV) ||
                          (m_op_i == `M_OP_REM))) begin

                    if (m_op_i == `M_OP_DIV)
                        div_result_q <= 32'h8000_0000;
                    else
                        div_result_q <= 32'h0000_0000;

                    div_busy_q <= 1'b0;
                    div_done_q <= 1'b1;

                end


                // =================================================
                // Normal iterative division
                // =================================================

                else begin

                    if (((m_op_i == `M_OP_DIV) ||
                         (m_op_i == `M_OP_REM)) &&
                        operand_a_i[31])

                        dividend_q <= -operand_a_i;

                    else
                        dividend_q <= operand_a_i;


                    if (((m_op_i == `M_OP_DIV) ||
                         (m_op_i == `M_OP_REM)) &&
                        operand_b_i[31])

                        divisor_q <= -operand_b_i;

                    else
                        divisor_q <= operand_b_i;


                    div_busy_q <= 1'b1;

                end
            end


            // ====================================================
            // Divider running
            // ====================================================

            else if (div_busy_q) begin

                dividend_q  <= dividend_next;
                quotient_q  <= quotient_next;
                remainder_q <= remainder_next;


                if (div_count_q == 6'd31) begin

                    div_busy_q <= 1'b0;
                    div_done_q <= 1'b1;


                    if (div_is_rem_q) begin

                        if (remainder_neg_q)
                            div_result_q <=
                                -remainder_next[31:0];
                        else
                            div_result_q <=
                                remainder_next[31:0];

                    end
                    else begin

                        if (quotient_neg_q)
                            div_result_q <=
                                -quotient_next;
                        else
                            div_result_q <=
                                quotient_next;

                    end

                end
                else begin

                    div_count_q <=
                        div_count_q + 6'd1;

                end
            end
        end
    end


    // ============================================================
    // Result mux
    // ============================================================

    always_comb begin

        if (!m_en_i)
            m_result_o = 32'b0;

        else if (!m_op_i[2])
            m_result_o = mul_result;

        else
            m_result_o = div_result_q;

    end

endmodule
