`timescale 1ns / 1ps
`include "simd_defines.svh"

// ============================================================================
// Module: simd_mac_engine
// Description:
//   4-lane SIMD Multiply-Accumulate engine.
//   - 4 x 8-bit MAC
//   - 4 x 16-bit MAC
//   - 4-lane balanced dot-product reduction
//   - Individual 32-bit accumulators per lane
//   - Master dot-product accumulator
//   - Saturation / overflow support through SIMD MAC lanes
// ============================================================================

module simd_mac_engine #(
    parameter int NUM_LANES  = 4,
    parameter int ACC_WIDTH  = 32,
    parameter int VEC_WIDTH  = 64
) (
    input  logic                   clk,
    input  logic                   rst_n,

    // Command & Control Interface
    input  logic                   valid_i,
    input  logic [2:0]             op_i,
    input  logic                   mode_16_i,
    input  logic                   clr_acc_i,
    input  logic                   sub_acc_i,
    input  logic                   sat_en_i,
    input  logic [NUM_LANES-1:0]   lane_mask_i,
    input  logic [1:0]             lane_sel_i,

    // Preload Interface
    input  logic [ACC_WIDTH-1:0]   preload_val_i,

    // Vector Operands
    input  logic [VEC_WIDTH-1:0]   vec_a_i,
    input  logic [VEC_WIDTH-1:0]   vec_b_i,

    // Execution Outputs
    output logic                   ready_o,
    output logic [127:0]           acc_vec_o,
    output logic [ACC_WIDTH-1:0]   scalar_out_o,
    output logic [ACC_WIDTH-1:0]   dot_result_o,
    output logic [NUM_LANES-1:0]   overflow_vec_o,
    output logic [NUM_LANES-1:0]   zero_vec_o
);

    // =========================================================================
    // 1. OPERATION DECODING
    // =========================================================================

    logic is_mac;
    logic is_dot;
    logic is_clear;
    logic is_write;

    assign is_mac   = (op_i == `SIMD_F3_VMAC8)  ||
                      (op_i == `SIMD_F3_VMAC16);

    assign is_dot   = (op_i == `SIMD_F3_VDOT8)  ||
                      (op_i == `SIMD_F3_VDOT16);

    assign is_clear = (op_i == `SIMD_F3_VCLR);
    assign is_write = (op_i == `SIMD_F3_VWR);

    // =========================================================================
    // 2. OPERAND UNPACKING
    // =========================================================================

    logic [15:0] lane_op_a [NUM_LANES-1:0];
    logic [15:0] lane_op_b [NUM_LANES-1:0];

    always_comb begin
        for (int i = 0; i < NUM_LANES; i++) begin
            if (mode_16_i) begin
                lane_op_a[i] = vec_a_i[i*16 +: 16];
                lane_op_b[i] = vec_b_i[i*16 +: 16];
            end
            else begin
                lane_op_a[i] = {
                    {8{vec_a_i[i*8+7]}},
                    vec_a_i[i*8 +: 8]
                };

                lane_op_b[i] = {
                    {8{vec_b_i[i*8+7]}},
                    vec_b_i[i*8 +: 8]
                };
            end
        end
    end

    // =========================================================================
    // 3. LANE CONTROL LOGIC
    // =========================================================================

    logic [NUM_LANES-1:0] lane_en;
    logic [NUM_LANES-1:0] lane_preload;

    logic [ACC_WIDTH-1:0] lane_acc [NUM_LANES-1:0];
    logic [ACC_WIDTH-1:0] lane_prod [NUM_LANES-1:0];
    logic [NUM_LANES-1:0] lane_overflow;
    logic [NUM_LANES-1:0] lane_zero;

    // Explicit 2-bit lane index.
    // This replaces the SpyGlass W216-triggering i[1:0] range select.

    always_comb begin

        for (int i = 0; i < NUM_LANES; i++) begin
            lane_en[i] = valid_i &&
                         lane_mask_i[i] &&
                         (is_mac || is_dot);

            lane_preload[i] = valid_i &&
                              is_write &&
                              (lane_sel_i == i);
        end
    end

    // =========================================================================
    // 4. SIMD MAC LANES
    // =========================================================================

    genvar g;

    generate
        for (g = 0; g < NUM_LANES; g++) begin : GEN_LANES

            simd_mac_lane #(
                .ACC_WIDTH(ACC_WIDTH)
            ) u_mac_lane (
                .clk           (clk),
                .rst_n         (rst_n),

                .en_i          (lane_en[g]),
                .clr_acc_i     (clr_acc_i || is_clear),
                .sub_acc_i     (sub_acc_i),
                .mode_16_i     (mode_16_i),
                .sat_en_i      (sat_en_i),

                .preload_en_i  (lane_preload[g]),
                .preload_val_i (preload_val_i),

                .operand_a_i   (lane_op_a[g]),
                .operand_b_i   (lane_op_b[g]),

                .acc_val_o     (lane_acc[g]),
                .product_o     (lane_prod[g]),
                .overflow_o    (lane_overflow[g]),
                .zero_o        (lane_zero[g])
            );

        end
    endgenerate

    // =========================================================================
    // 5. BALANCED REDUCTION ADDER TREE
    // =========================================================================

    logic signed [ACC_WIDTH-1:0] product_s0;
    logic signed [ACC_WIDTH-1:0] product_s1;
    logic signed [ACC_WIDTH-1:0] product_s2;
    logic signed [ACC_WIDTH-1:0] product_s3;

    logic signed [ACC_WIDTH:0]   sum_01;
    logic signed [ACC_WIDTH:0]   sum_23;
    logic signed [ACC_WIDTH+1:0] dot_sum_full;
    logic signed [ACC_WIDTH-1:0] dot_prod_sum;

    assign product_s0 = $signed(lane_prod[0]);
    assign product_s1 = $signed(lane_prod[1]);
    assign product_s2 = $signed(lane_prod[2]);
    assign product_s3 = $signed(lane_prod[3]);

    assign sum_01 =
        $signed({product_s0[ACC_WIDTH-1], product_s0}) +
        $signed({product_s1[ACC_WIDTH-1], product_s1});

    assign sum_23 =
        $signed({product_s2[ACC_WIDTH-1], product_s2}) +
        $signed({product_s3[ACC_WIDTH-1], product_s3});

    assign dot_sum_full =
        $signed({sum_01[ACC_WIDTH], sum_01}) +
        $signed({sum_23[ACC_WIDTH], sum_23});

    assign dot_prod_sum = dot_sum_full[ACC_WIDTH-1:0];

    // =========================================================================
    // 6. MASTER DOT PRODUCT ACCUMULATOR
    // =========================================================================

    logic signed [ACC_WIDTH-1:0] dot_acc_q;

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin
            dot_acc_q <= '0;
        end

        else begin

            if (valid_i &&
                is_write &&
                (lane_sel_i == 2'b00)) begin

                dot_acc_q <= $signed(preload_val_i);
            end

            else if (valid_i && is_clear) begin
                dot_acc_q <= '0;
            end

            else if (valid_i && is_dot) begin

                if (clr_acc_i) begin
                    dot_acc_q <= sub_acc_i ?
                                 -dot_prod_sum :
                                 dot_prod_sum;
                end

                else if (sub_acc_i) begin
                    dot_acc_q <= dot_acc_q - dot_prod_sum;
                end

                else begin
                    dot_acc_q <= dot_acc_q + dot_prod_sum;
                end

            end
        end
    end

    // =========================================================================
    // 7. OUTPUT ASSIGNMENTS
    // =========================================================================

    assign acc_vec_o =
        {
            lane_acc[3],
            lane_acc[2],
            lane_acc[1],
            lane_acc[0]
        };

    assign overflow_vec_o = lane_overflow;
    assign zero_vec_o     = lane_zero;
    assign dot_result_o   = dot_acc_q;

    assign ready_o = 1'b1;

    // =========================================================================
    // 8. SCALAR READBACK
    // =========================================================================

    always_comb begin

        if (is_dot) begin
            scalar_out_o = dot_acc_q;
        end

        else begin
            case (lane_sel_i)

                2'b00:
                    scalar_out_o = lane_acc[0];

                2'b01:
                    scalar_out_o = lane_acc[1];

                2'b10:
                    scalar_out_o = lane_acc[2];

                2'b11:
                    scalar_out_o = lane_acc[3];

                default:
                    scalar_out_o = lane_acc[0];

            endcase
        end
    end

endmodule
