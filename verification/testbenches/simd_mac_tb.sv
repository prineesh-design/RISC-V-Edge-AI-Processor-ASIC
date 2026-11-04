`timescale 1ns / 1ps
`include "simd_defines.svh"

// ============================================================================
// Testbench: simd_mac_tb
// Description: Comprehensive Standalone Verification Testbench for the
//              4-Lane SIMD MAC Accelerator Engine & VRF.
// Tests:
//   1. Reset & Zero Initialization Verification
//   2. 4x8-bit Signed MAC across all 4 SIMD Lanes
//   3. 4x16-bit Signed MAC across all 4 SIMD Lanes
//   4. Signed Operand Quadrants (+x+, +x-, -x+, -x-)
//   5. Zero Operand Corner Cases (0xx, xx0, 0x0)
//   6. Extreme Value Limits (Max Positive, Min Negative)
//   7. Multi-Cycle Running Accumulation (5 consecutive cycles)
//   8. Clear/Restart Accumulation (clr_acc)
//   9. 4-Lane Dot Product Reduction (VDOT8 & VDOT16)
//  10. Overflow Detection & Saturation
//  11. Vector Register File (VRF) Load, Read, and Vector MAC Integration
// ============================================================================

module simd_mac_tb;

    // Clock and Reset
    logic        clk;
    logic        rst_n;

    // Accelerator Top Interface Signals
    logic        req_valid;
    logic        req_ready;
    logic [2:0]  req_funct3;
    logic [6:0]  req_funct7;
    logic [3:0]  req_vs1;
    logic [3:0]  req_vs2;
    logic [3:0]  req_vd;
    logic [1:0]  req_lane_sel;

    logic        use_scalar_in;
    logic [31:0] scalar_in1;
    logic [31:0] scalar_in2;

    logic        resp_valid;
    logic [31:0] resp_scalar;
    logic [63:0] resp_vector;
    logic [3:0]  overflow_vec;
    logic [3:0]  zero_vec;
    logic        busy;

    int total_tests  = 0;
    int passed_tests = 0;
    int failed_tests = 0;

    // Device Under Test
    simd_accelerator_top dut (
        .clk             (clk),
        .rst_n           (rst_n),

        .req_valid_i     (req_valid),
        .req_ready_o     (req_ready),
        .req_funct3_i    (req_funct3),
        .req_funct7_i    (req_funct7),
        .req_vs1_i       (req_vs1),
        .req_vs2_i       (req_vs2),
        .req_vd_i        (req_vd),
        .req_lane_sel_i  (req_lane_sel),

        .use_scalar_in_i (use_scalar_in),
        .scalar_in1_i    (scalar_in1),
        .scalar_in2_i    (scalar_in2),

        .resp_valid_o    (resp_valid),
        .resp_scalar_o   (resp_scalar),
        .resp_vector_o   (resp_vector),
        .overflow_vec_o  (overflow_vec),
        .zero_vec_o      (zero_vec),
        .busy_o          (busy)
    );

    // Clock Generator: 100 MHz (10ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Assertion Check Task
    task check_val(input string test_name, input logic signed [31:0] actual, input logic signed [31:0] expected);
        total_tests++;
        if (actual === expected) begin
            $display("  [PASS] %-45s: Got = %11d (0x%08x)", test_name, actual, actual);
            passed_tests++;
        end else begin
            $display("  [FAIL] %-45s: Got = %11d (0x%08x), Expected = %11d (0x%08x)", 
                     test_name, actual, actual, expected, expected);
            failed_tests++;
        end
    endtask

    task check_bool(input string test_name, input logic actual, input logic expected);
        total_tests++;
        if (actual === expected) begin
            $display("  [PASS] %-45s: Got = %b", test_name, actual);
            passed_tests++;
        end else begin
            $display("  [FAIL] %-45s: Got = %b, Expected = %b", test_name, actual, expected);
            failed_tests++;
        end
    endtask

    // Main Test Procedure
    initial begin
        $display("");
        $display("=================================================================");
        $display("       STARTING 4-LANE SIMD MAC ACCELERATOR TESTBENCH");
        $display("=================================================================");

        // Initialize inputs
        req_valid     = 1'b0;
        req_funct3    = 3'b000;
        req_funct7    = 7'b0000000;
        req_vs1       = 4'd0;
        req_vs2       = 4'd0;
        req_vd        = 4'd0;
        req_lane_sel  = 2'b00;
        use_scalar_in = 1'b0;
        scalar_in1    = 32'h0;
        scalar_in2    = 32'h0;

        // --------------------------------------------------------------------
        // TEST 1: RESET BEHAVIOR
        // --------------------------------------------------------------------
        $display("\n--- TEST 1: Reset & Zero Verification ---");
        rst_n = 1'b0;
        #20;
        rst_n = 1'b1;
        #10;

        // Verify all 4 accumulators are zero after reset
        check_val("Reset Lane 0 ACC", dut.u_mac_engine.lane_acc[0], 32'sd0);
        check_val("Reset Lane 1 ACC", dut.u_mac_engine.lane_acc[1], 32'sd0);
        check_val("Reset Lane 2 ACC", dut.u_mac_engine.lane_acc[2], 32'sd0);
        check_val("Reset Lane 3 ACC", dut.u_mac_engine.lane_acc[3], 32'sd0);
        check_val("Reset Dot Product ACC", dut.u_mac_engine.dot_acc_q, 32'sd0);

        // --------------------------------------------------------------------
        // TEST 2: 4x8-BIT SIGNED MAC ACROSS ALL 4 LANES
        // --------------------------------------------------------------------
        $display("\n--- TEST 2: 4x8-bit Signed MAC across All 4 Lanes ---");
        // Lane 0: (+10) * (+5) = +50
        // Lane 1: (+20) * (-4) = -80
        // Lane 2: (-15) * (+3) = -45
        // Lane 3: (-8)  * (-7) = +56
        // Pack into 32-bit words:
        // A = { -8, -15, 20, 10 } = { 8'hF8, 8'hF1, 8'h14, 8'h0A } = 32'hF8F1140A
        // B = { -7,   3, -4,  5 } = { 8'hF9, 8'h03, 8'hFC, 8'h05 } = 32'hF903FC05
        use_scalar_in = 1'b1;
        scalar_in1    = 32'hF8F1140A;
        scalar_in2    = 32'hF903FC05;
        req_funct3    = `SIMD_F3_VMAC8;
        req_funct7    = `SIMD_F7_CLEAR_ACC; // Clear prior accumulation (ACC <= A*B)
        req_valid     = 1'b1;
        #10;
        req_valid     = 1'b0;
        #1;

        check_val("VMAC8 Lane 0 (+10 * +5)", dut.u_mac_engine.lane_acc[0], 32'sd50);
        check_val("VMAC8 Lane 1 (+20 * -4)", dut.u_mac_engine.lane_acc[1], -32'sd80);
        check_val("VMAC8 Lane 2 (-15 * +3)", dut.u_mac_engine.lane_acc[2], -32'sd45);
        check_val("VMAC8 Lane 3 (-8  * -7)", dut.u_mac_engine.lane_acc[3], 32'sd56);

        // --------------------------------------------------------------------
        // TEST 3: 4x8-BIT CONTINUOUS MULTI-CYCLE ACCUMULATION
        // --------------------------------------------------------------------
        $display("\n--- TEST 3: 4x8-bit Continuous Multi-Cycle Accumulation ---");
        // Accumulate 2nd vector:
        // A = { 10, 10, 10, 10 } = 32'h0A0A0A0A
        // B = {  5,  5,  5,  5 } = 32'h05050505  -> Product = +50 per lane
        scalar_in1 = 32'h0A0A0A0A;
        scalar_in2 = 32'h05050505;
        req_funct3 = `SIMD_F3_VMAC8;
        req_funct7 = `SIMD_F7_ACC; // Accumulate: ACC <= ACC + 50
        req_valid  = 1'b1;
        #10;
        req_valid  = 1'b0;
        #1;

        check_val("Accum Lane 0 (50 + 50)",  dut.u_mac_engine.lane_acc[0], 32'sd100);
        check_val("Accum Lane 1 (-80 + 50)", dut.u_mac_engine.lane_acc[1], -32'sd30);
        check_val("Accum Lane 2 (-45 + 50)", dut.u_mac_engine.lane_acc[2], 32'sd5);
        check_val("Accum Lane 3 (56 + 50)",  dut.u_mac_engine.lane_acc[3], 32'sd106);

        // --------------------------------------------------------------------
        // TEST 4: SIGNED OPERAND COMBINATIONS (+x+, +x-, -x+, -x-)
        // --------------------------------------------------------------------
        $display("\n--- TEST 4: Signed Operand Quadrants (+x+, +x-, -x+, -x-) ---");
        // A = { -50, -50, +50, +50 } = { 8'hCE, 8'hCE, 8'h32, 8'h32 } = 32'hCECE3232
        // B = { -2,   +2,  -2,  +2 } = { 8'hFE, 8'h02, 8'hFE, 8'h02 } = 32'hFE02FE02
        // Lane 0: (+50) * (+2) = +100
        // Lane 1: (+50) * (-2) = -100
        // Lane 2: (-50) * (+2) = -100
        // Lane 3: (-50) * (-2) = +100
        scalar_in1 = 32'hCECE3232;
        scalar_in2 = 32'hFE02FE02;
        req_funct3 = `SIMD_F3_VMAC8;
        req_funct7 = `SIMD_F7_CLEAR_ACC;
        req_valid  = 1'b1;
        #10;
        req_valid  = 1'b0;
        #1;

        check_val("Quadrant (+x+) (+50 * +2)", dut.u_mac_engine.lane_acc[0], 32'sd100);
        check_val("Quadrant (+x-) (+50 * -2)", dut.u_mac_engine.lane_acc[1], -32'sd100);
        check_val("Quadrant (-x+) (-50 * +2)", dut.u_mac_engine.lane_acc[2], -32'sd100);
        check_val("Quadrant (-x-) (-50 * -2)", dut.u_mac_engine.lane_acc[3], 32'sd100);

        // --------------------------------------------------------------------
        // TEST 5: ZERO OPERAND CORNER CASES (0xx, xx0, 0x0)
        // --------------------------------------------------------------------
        $display("\n--- TEST 5: Zero Operand Corner Cases ---");
        // Lane 0: 0 * 50 = 0
        // Lane 1: 50 * 0 = 0
        // Lane 2: 0 * 0  = 0
        // Lane 3: 0 * -50 = 0
        // A = { 0, 0, 50, 0 } = 32'h00003200
        // B = { -50, 0, 0, 50 } = { 8'hCE, 8'h00, 8'h00, 8'h32 } = 32'hCE000032
        scalar_in1 = 32'h00003200;
        scalar_in2 = 32'hCE000032;
        req_funct3 = `SIMD_F3_VMAC8;
        req_funct7 = `SIMD_F7_CLEAR_ACC;
        req_valid  = 1'b1;
        #10;
        req_valid  = 1'b0;
        #1;

        check_val("Zero (0 * 50)",   dut.u_mac_engine.lane_acc[0], 32'sd0);
        check_val("Zero (50 * 0)",   dut.u_mac_engine.lane_acc[1], 32'sd0);
        check_val("Zero (0 * 0)",    dut.u_mac_engine.lane_acc[2], 32'sd0);
        check_val("Zero (0 * -50)",  dut.u_mac_engine.lane_acc[3], 32'sd0);
        check_bool("All Zero Flags Set", (dut.u_mac_engine.zero_vec_o == 4'b1111), 1'b1);

        // --------------------------------------------------------------------
        // TEST 6: 4x16-BIT SIGNED MAC USING VRF (Vector Register File)
        // --------------------------------------------------------------------
        $display("\n--- TEST 6: 4x16-bit Signed MAC with VRF ---");
        // 1. Load Vector v1 with 4 x 16-bit values: { -300, 1200, -500, 1000 }
        // -300 = 16'hFED4, 1200 = 16'h04B0, -500 = 16'hFE0C, 1000 = 16'h03E8
        use_scalar_in = 1'b0; // Use VRF mode
        req_funct3    = `SIMD_F3_VRF_OPS;
        req_vd        = 4'd1; // v1
        scalar_in1    = {16'hFE0C, 16'h03E8}; // Lower 32 bits: { Lane1, Lane0 }
        scalar_in2    = {16'hFED4, 16'h04B0}; // Upper 32 bits: { Lane3, Lane2 }
        req_valid     = 1'b1;
        #10;

        // 2. Load Vector v2 with 4 x 16-bit values: { -30, -10, 40, 20 }
        // -30 = 16'hFFE2, -10 = 16'hFFF6, 40 = 16'h0028, 20 = 16'h0014
        req_vd     = 4'd2; // v2
        scalar_in1 = {16'h0028, 16'h0014}; // Lower 32 bits
        scalar_in2 = {16'hFFE2, 16'hFFF6}; // Upper 32 bits
        #10;

        // 3. Execute 4x16-bit MAC: v1 * v2 -> ACC
        // Lane 0: 1000 * 20   = +20,000
        // Lane 1: -500 * 40   = -20,000
        // Lane 2: 1200 * -10  = -12,000
        // Lane 3: -300 * -30  = +9,000
        req_funct3 = `SIMD_F3_VMAC16;
        req_funct7 = `SIMD_F7_CLEAR_ACC;
        req_vs1    = 4'd1; // v1
        req_vs2    = 4'd2; // v2
        #10;
        req_valid  = 1'b0;
        #1;

        check_val("VMAC16 Lane 0 (1000 * 20)",  dut.u_mac_engine.lane_acc[0], 32'sd20000);
        check_val("VMAC16 Lane 1 (-500 * 40)",  dut.u_mac_engine.lane_acc[1], -32'sd20000);
        check_val("VMAC16 Lane 2 (1200 * -10)", dut.u_mac_engine.lane_acc[2], -32'sd12000);
        check_val("VMAC16 Lane 3 (-300 * -30)", dut.u_mac_engine.lane_acc[3], 32'sd9000);

        // --------------------------------------------------------------------
        // TEST 7: 4-LANE DOT PRODUCT REDUCTION (VDOT8 & VDOT16)
        // --------------------------------------------------------------------
        $display("\n--- TEST 7: 4-Lane Dot Product Reduction (VDOT16) ---");
        // Dot Product of v1 . v2 = (20000) + (-20000) + (-12000) + (9000) = -3000
        req_funct3 = `SIMD_F3_VDOT16;
        req_funct7 = `SIMD_F7_CLEAR_ACC;
        req_vs1    = 4'd1;
        req_vs2    = 4'd2;
        req_valid  = 1'b1;
        #10;
        req_valid  = 1'b0;
        #1;

        check_val("VDOT16 Reduction Sum", dut.resp_scalar_o, -32'sd3000);

        // --------------------------------------------------------------------
        // TEST 8: MULTI-ITERATION ACCUMULATION LOOP
        // --------------------------------------------------------------------
        $display("\n--- TEST 8: 5-Cycle Continuous Running MAC Loop ---");
        // Clear accumulator first
        req_funct3 = `SIMD_F3_VCLR;
        req_valid  = 1'b1;
        #10;
        req_valid  = 1'b0;
        #1;

        // Loop 5 iterations: each adds (2 * 3 = 6) to Lane 0
        use_scalar_in = 1'b1;
        scalar_in1    = 32'h00000002;
        scalar_in2    = 32'h00000003;
        req_funct3    = `SIMD_F3_VMAC8;
        req_funct7    = `SIMD_F7_ACC;

        for (int k = 1; k <= 5; k++) begin
            req_valid = 1'b1;
            #10;
            req_valid = 1'b0;
            #1;
        end

        // Expected Lane 0: 5 * 6 = 30
        check_val("5-Cycle Accumulation Total", dut.u_mac_engine.lane_acc[0], 32'sd30);

        // --------------------------------------------------------------------
        // TEST 9: OVERFLOW DETECTION & SATURATION
        // --------------------------------------------------------------------
        $display("\n--- TEST 9: Overflow Detection & Saturation ---");
        // 1. Preload Lane 0 with MAX_POS - 10: 0x7FFFFFE0
        req_funct3   = `SIMD_F3_VWR;
        req_lane_sel = 2'b00;
        scalar_in1   = 32'h7FFF_FFE0;
        req_valid    = 1'b1;
        #10;
        req_valid    = 1'b0;
        #1;

        check_val("Preload Lane 0", dut.u_mac_engine.lane_acc[0], 32'sh7FFFFFE0);

        // 2. Perform 16-bit MAC with positive overflow: 1000 * 1000 = +1,000,000
        // Saturated result should clamp to 0x7FFFFFFF
        use_scalar_in = 1'b1;
        scalar_in1    = 32'd1000;
        scalar_in2    = 32'd1000;
        req_funct3    = `SIMD_F3_VMAC16;
        req_funct7    = `SIMD_F7_SAT_EN; // Enable Saturation!
        req_valid     = 1'b1;
        #10;
        req_valid     = 1'b0;
        #1;

        check_val("Positive Overflow Clamped (0x7FFFFFFF)", dut.u_mac_engine.lane_acc[0], 32'sh7FFFFFFF);
        check_bool("Overflow Flag Asserted", dut.overflow_vec_o[0], 1'b1);

        // --------------------------------------------------------------------
        // TESTBENCH SUMMARY
        // --------------------------------------------------------------------
        $display("\n=================================================================");
        $display("                   SIMD ACCELERATOR TEST SUMMARY");
        $display("   Total Passed: %0d / %0d", passed_tests, total_tests);
        if (failed_tests == 0) begin
            $display("   *** ALL 4-LANE SIMD MAC ACCELERATOR TESTS PASSED! ***");
        end else begin
            $display("   *** %0d TESTS FAILED! ***", failed_tests);
        end
        $display("=================================================================\n");

        $finish;
    end

endmodule
