`ifndef SIMD_DEFINES_SVH
`define SIMD_DEFINES_SVH

// ============================================================================
// File: simd_defines.svh
// Description: Operation encodings, parameters, and constants for the
//              4-Lane SIMD MAC Accelerator & Vector Register File.
// ============================================================================

// Custom RISC-V Opcode for SIMD Accelerator
`define OPCODE_CUSTOM_SIMD    7'b0001011 // OPCODE_CUSTOM_0

// Funct3 Encodings for SIMD Accelerator Instructions
`define SIMD_F3_VMAC8         3'b000 // 4x 8-bit Parallel SIMD MAC (Accumulate in each lane)
`define SIMD_F3_VMAC16        3'b001 // 4x 16-bit Parallel SIMD MAC (Accumulate in each lane)
`define SIMD_F3_VDOT8         3'b010 // 4x 8-bit Dot Product Reduction (Sum across all 4 lanes)
`define SIMD_F3_VDOT16        3'b011 // 4x 16-bit Dot Product Reduction (Sum across all 4 lanes)
`define SIMD_F3_VCLR          3'b100 // Clear Accumulator(s)
`define SIMD_F3_VRD           3'b101 // Read Accumulator(s)
`define SIMD_F3_VWR           3'b110 // Write/Preload Accumulator(s)
`define SIMD_F3_VRF_OPS       3'b111 // Vector Register File Operations (VLD, VST, VADD, etc.)

// Funct7 Encodings for Control Sub-Operations
`define SIMD_F7_ACC           7'b0000000 // Standard Accumulate: ACC <= ACC + (A * B)
`define SIMD_F7_CLEAR_ACC     7'b0000001 // Clear then Multiply: ACC <= A * B
`define SIMD_F7_SUB_ACC       7'b0000010 // Subtract Accumulate: ACC <= ACC - (A * B)
`define SIMD_F7_SAT_EN        7'b0000100 // Enable Saturation on Overflow

// SIMD MAC Operational Modes
typedef enum logic [1:0] {
    SIMD_MODE_INT8  = 2'b00, // 4 parallel 8-bit signed lanes
    SIMD_MODE_INT16 = 2'b01  // 4 parallel 16-bit signed lanes
} simd_mode_e;

typedef enum logic [2:0] {
    SIMD_OP_NOP   = 3'b000,
    SIMD_OP_MAC   = 3'b001, // Parallel 4-lane MAC
    SIMD_OP_DOT   = 3'b010, // 4-lane Dot Product reduction sum
    SIMD_OP_CLEAR = 3'b011, // Zero out accumulator(s)
    SIMD_OP_READ  = 3'b100, // Read accumulator value
    SIMD_OP_WRITE = 3'b101  // Write accumulator value
} simd_op_e;

// Architecture Parameters
`define SIMD_NUM_LANES        4
`define SIMD_INT8_WIDTH       8
`define SIMD_INT16_WIDTH      16
`define SIMD_VEC_WIDTH        64   // 4 lanes * 16 bits = 64 bits
`define SIMD_ACC_WIDTH        32   // 32-bit accumulator per lane
`define SIMD_VRF_DEPTH        16   // 16 Vector Registers (v0 to v15)

`endif // SIMD_DEFINES_SVH
