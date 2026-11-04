`timescale 1ns / 1ps
`include "simd_defines.svh"

// ============================================================================
// Module: simd_accelerator_top
// Description: Top-Level 4-Lane SIMD MAC Accelerator with Vector Register File.
//              Provides a clean, decoupled coprocessor interface for seamless
//              future integration with riscv_core.sv or memory bus.
// ============================================================================

module simd_accelerator_top (
    input  logic                   clk,
    input  logic                   rst_n,

    // Instruction / Request Interface
    input  logic                   req_valid_i,     // Valid accelerator instruction
    output logic                   req_ready_o,     // Accelerator ready to accept request

    input  logic [2:0]             req_funct3_i,    // SIMD Instruction Funct3
    input  logic [6:0]             req_funct7_i,    // SIMD Instruction Funct7
    input  logic [3:0]             req_vs1_i,       // Vector Register Source 1 Address
    input  logic [3:0]             req_vs2_i,       // Vector Register Source 2 Address
    input  logic [3:0]             req_vd_i,        // Vector Register Dest Address
    input  logic [1:0]             req_lane_sel_i,  // Lane selection for scalar readback

    // CPU Scalar Register Direct Data (Direct injection mode)
    input  logic                   use_scalar_in_i, // 1: Use direct 32-bit scalar inputs instead of VRF
    input  logic [31:0]            scalar_in1_i,    // CPU rs1 data (e.g. packed 4x8-bit or 2x16-bit)
    input  logic [31:0]            scalar_in2_i,    // CPU rs2 data (e.g. packed 4x8-bit or 2x16-bit)

    // Response / Result Interface
    output logic                   resp_valid_o,    // Valid response available
    output logic [31:0]            resp_scalar_o,   // 32-bit scalar result for CPU writeback
    output logic [63:0]            resp_vector_o,   // 64-bit vector result
    output logic [3:0]             overflow_vec_o,  // Per-lane overflow indicators
    output logic [3:0]             zero_vec_o,      // Per-lane zero indicators
    output logic                   busy_o           // Accelerator busy indicator
);

    // ========================================================================
    // 1. CONTROL SIGNAL DECODING
    // ========================================================================

    logic mode_16;
    logic clr_acc;
    logic sub_acc;
    logic sat_en;
    logic is_mac_op;
    logic is_dot_op;
    logic is_vrf_write;

    assign mode_16   = (req_funct3_i == `SIMD_F3_VMAC16 || req_funct3_i == `SIMD_F3_VDOT16);
    assign clr_acc   = (req_funct7_i == `SIMD_F7_CLEAR_ACC) || (req_funct3_i == `SIMD_F3_VCLR);
    assign sub_acc   = (req_funct7_i == `SIMD_F7_SUB_ACC);
    assign sat_en    = (req_funct7_i == `SIMD_F7_SAT_EN);

    assign is_mac_op = (req_funct3_i == `SIMD_F3_VMAC8  || req_funct3_i == `SIMD_F3_VMAC16);
    assign is_dot_op = (req_funct3_i == `SIMD_F3_VDOT8  || req_funct3_i == `SIMD_F3_VDOT16);

    // ========================================================================
    // 2. VECTOR REGISTER FILE (VRF) INSTANTIATION
    // ========================================================================

    logic [63:0] vrf_rdata_a;
    logic [63:0] vrf_rdata_b;
    logic [63:0] vrf_wdata;
    logic        vrf_we;
    logic [7:0]  vrf_wstrb;

    simd_vrf #(
        .NUM_REGS(16),
        .VEC_WIDTH(64),
        .ADDR_WIDTH(4)
    ) u_vrf (
        .clk       (clk),
        .rst_n     (rst_n),

        .raddr_a_i (req_vs1_i),
        .rdata_a_o (vrf_rdata_a),

        .raddr_b_i (req_vs2_i),
        .rdata_b_o (vrf_rdata_b),

        .we_i      (vrf_we),
        .waddr_i   (req_vd_i),
        .wstrb_i   (vrf_wstrb),
        .wdata_i   (vrf_wdata)
    );

    // Operand Routing (Direct Scalar Injection vs VRF)
    logic [63:0] engine_vec_a;
    logic [63:0] engine_vec_b;

    always_comb begin
        if (use_scalar_in_i) begin
            // Packed 32-bit from CPU broadcasted or placed into low half
            engine_vec_a = {32'h0, scalar_in1_i};
            engine_vec_b = {32'h0, scalar_in2_i};
        end else begin
            engine_vec_a = vrf_rdata_a;
            engine_vec_b = vrf_rdata_b;
        end
    end

    // ========================================================================
    // 3. 4-LANE SIMD MAC ENGINE INSTANTIATION
    // ========================================================================

    logic [127:0] engine_acc_vec;
    logic [31:0]  engine_scalar_out;
    logic [31:0]  engine_dot_result;
    logic [3:0]   engine_overflow;
    logic [3:0]   engine_zero;
    logic         engine_ready;

    simd_mac_engine #(
        .NUM_LANES(4),
        .ACC_WIDTH(32),
        .VEC_WIDTH(64)
    ) u_mac_engine (
        .clk            (clk),
        .rst_n          (rst_n),

        .valid_i        (req_valid_i),
        .op_i           (req_funct3_i),
        .mode_16_i      (mode_16),
        .clr_acc_i      (clr_acc),
        .sub_acc_i      (sub_acc),
        .sat_en_i       (sat_en),
        .lane_mask_i    (4'b1111),
        .lane_sel_i     (req_lane_sel_i),

        .preload_val_i  (scalar_in1_i),

        .vec_a_i        (engine_vec_a),
        .vec_b_i        (engine_vec_b),

        .ready_o        (engine_ready),
        .acc_vec_o      (engine_acc_vec),
        .scalar_out_o   (engine_scalar_out),
        .dot_result_o   (engine_dot_result),
        .overflow_vec_o (engine_overflow),
        .zero_vec_o     (engine_zero)
    );

    // ========================================================================
    // 4. VRF WRITEBACK & RESULT ROUTING
    // ========================================================================

    always_comb begin
        // Writeback to VRF on vector operations
        if (req_valid_i && (req_funct3_i == `SIMD_F3_VRF_OPS)) begin
            vrf_we    = 1'b1;
            vrf_wstrb = 8'hFF;
            vrf_wdata = {scalar_in2_i, scalar_in1_i}; // Load 64-bit vector from two 32-bit words
        end else if (req_valid_i && is_mac_op && (req_funct7_i[3] == 1'b1)) begin
            // Optional: Store 4x16-bit saturated accumulator lower portions into VRF
            vrf_we    = 1'b1;
            vrf_wstrb = 8'hFF;
            vrf_wdata = {engine_acc_vec[96 +: 16], engine_acc_vec[64 +: 16],
                         engine_acc_vec[32 +: 16], engine_acc_vec[0  +: 16]};
        end else begin
            vrf_we    = 1'b0;
            vrf_wstrb = 8'h00;
            vrf_wdata = 64'h0;
        end
    end

    // Response signals
    assign req_ready_o    = engine_ready;
    assign resp_valid_o   = req_valid_i;
    assign resp_scalar_o  = is_dot_op ? engine_dot_result : engine_scalar_out;
    assign resp_vector_o  = {engine_acc_vec[96 +: 16], engine_acc_vec[64 +: 16],
                             engine_acc_vec[32 +: 16], engine_acc_vec[0  +: 16]};
    assign overflow_vec_o = engine_overflow;
    assign zero_vec_o     = engine_zero;
    assign busy_o         = 1'b0; // Single-cycle pipeline execution

endmodule
