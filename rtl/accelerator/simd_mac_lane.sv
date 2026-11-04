`timescale 1ns / 1ps
`include "simd_defines.svh"

// ============================================================================
// Module: simd_mac_lane
// Description: Individual SIMD Multiply-Accumulate (MAC) Datapath Lane.
//              - Signed 8-bit x 8-bit & 16-bit x 16-bit multiplication
//              - 32-bit signed accumulator
//              - Supports clear/restart, running accumulation, subtraction,
//                saturation, and direct preload.
// ============================================================================

module simd_mac_lane #(
    parameter int ACC_WIDTH = 32
) (
    input  logic                   clk,
    input  logic                   rst_n,

    // Control Signals
    input  logic                   en_i,         // Lane execution enable
    input  logic                   clr_acc_i,    // 1: Clear prior accumulation (ACC <= Product or ACC <= 0)
    input  logic                   sub_acc_i,    // 1: Subtract product (ACC <= ACC - Product)
    input  logic                   mode_16_i,    // 0: 8-bit signed MAC, 1: 16-bit signed MAC
    input  logic                   sat_en_i,     // 1: Enable saturation on overflow
    input  logic                   preload_en_i, // 1: Preload accumulator from preload_val_i
    input  logic [ACC_WIDTH-1:0]   preload_val_i,// Direct preload value

    // Data Operands (Explicitly treated as signed)
    input  logic [15:0]            operand_a_i,
    input  logic [15:0]            operand_b_i,

    // Outputs
    output logic [ACC_WIDTH-1:0]   acc_val_o,    // 32-bit accumulator register output
    output logic [ACC_WIDTH-1:0]   product_o,    // 32-bit sign-extended product
    output logic                   overflow_o,   // Overflow indicator
    output logic                   zero_o        // Zero flag
);

    // ========================================================================
    // 1. SIGNED MULTIPLIER DATAPATH
    // ========================================================================

    logic signed [7:0]   op_a_8;
    logic signed [7:0]   op_b_8;
    logic signed [15:0]  prod_8;

    logic signed [15:0]  op_a_16;
    logic signed [15:0]  op_b_16;
    logic signed [31:0]  prod_16;

    logic signed [31:0]  product_signed;

    assign op_a_8  = $signed(operand_a_i[7:0]);
    assign op_b_8  = $signed(operand_b_i[7:0]);
    assign prod_8  = op_a_8 * op_b_8;

    assign op_a_16 = $signed(operand_a_i[15:0]);
    assign op_b_16 = $signed(operand_b_i[15:0]);
    assign prod_16 = op_a_16 * op_b_16;

    always_comb begin
        if (mode_16_i) begin
            product_signed = prod_16;
        end else begin
            product_signed = {{16{prod_8[15]}}, prod_8};
        end
    end

    assign product_o = product_signed;

    // ========================================================================
    // 2. ACCUMULATION & OVERFLOW / SATURATION LOGIC
    // ========================================================================

    logic signed [ACC_WIDTH-1:0] acc_q;
    logic signed [ACC_WIDTH-1:0] term_to_add;
    logic signed [ACC_WIDTH:0]   next_acc_ext;
    logic signed [ACC_WIDTH-1:0] next_acc_sat;
    logic                        overflow_detected;

    // Determine add vs subtract
    always_comb begin
        if (sub_acc_i) begin
            term_to_add = -product_signed;
        end else begin
            term_to_add = product_signed;
        end
    end

    // 33-bit accumulation:
    // When clr_acc_i is asserted, start fresh with term_to_add (do not include prior acc_q)
    always_comb begin
        if (clr_acc_i) begin
            next_acc_ext = {term_to_add[ACC_WIDTH-1], term_to_add};
        end else begin
            next_acc_ext = $signed({acc_q[ACC_WIDTH-1], acc_q}) + $signed({term_to_add[ACC_WIDTH-1], term_to_add});
        end
    end

    // Two's complement overflow detection: sign bit != 33rd sign extension bit
    assign overflow_detected = (next_acc_ext[ACC_WIDTH] != next_acc_ext[ACC_WIDTH-1]);

    // Optional Saturation clamping
    always_comb begin
        if (sat_en_i && overflow_detected) begin
            if (next_acc_ext[ACC_WIDTH] == 1'b0) begin
                // Positive Overflow -> Max Positive: 0x7FFFFFFF
                next_acc_sat = {1'b0, {(ACC_WIDTH-1){1'b1}}};
            end else begin
                // Negative Overflow -> Min Negative: 0x80000000
                next_acc_sat = {1'b1, {(ACC_WIDTH-1){1'b0}}};
            end
        end else begin
            next_acc_sat = next_acc_ext[ACC_WIDTH-1:0];
        end
    end

    // ========================================================================
    // 3. ACCUMULATOR REGISTER
    // ========================================================================

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            acc_q <= '0;
        end else begin
            // 1. Highest Priority: Preload
            if (preload_en_i) begin
                acc_q <= preload_val_i;
            end
            // 2. Standalone Clear (VCLR without MAC execution)
            else if (clr_acc_i && !en_i) begin
                acc_q <= '0;
            end
            // 3. Active MAC Operation (Clear+MAC or Running Accumulate)
            else if (en_i) begin
                acc_q <= next_acc_sat;
            end
        end
    end

    // Output assignments
    assign acc_val_o  = acc_q;
    assign overflow_o = overflow_detected;
    assign zero_o     = (acc_q == '0);

endmodule