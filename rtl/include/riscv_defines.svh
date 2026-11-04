`ifndef RISCV_DEFINES_SVH
`define RISCV_DEFINES_SVH

// ============================================================================
// RISC-V RV32IM Opcodes ([6:0])
// ============================================================================
`define OPCODE_LOAD     7'b0000011
`define OPCODE_STORE    7'b0100011
`define OPCODE_BRANCH   7'b1100011
`define OPCODE_JALR     7'b1100111
`define OPCODE_JAL      7'b1101111
`define OPCODE_OP_IMM   7'b0010011 // Arithmetic/Logic with Immediate
`define OPCODE_OP       7'b0110011 // Arithmetic/Logic Register-Register / M-Extension
`define OPCODE_LUI      7'b0110111
`define OPCODE_AUIPC    7'b0010111
`define OPCODE_SYSTEM   7'b1110011 // ecall, ebreak, CSRs

// Custom Opcodes for SIMD Extension
`define OPCODE_CUSTOM_0 7'b0001011 // VLD, VST, VMAC, VDOT

// ============================================================================
// Funct7 Constants
// ============================================================================
`define FUNCT7_BASE     7'b0000000
`define FUNCT7_ALT      7'b0100000 // SUB, SRA
`define FUNCT7_M_EXT    7'b0000001 // RV32M Standard Extension

// ============================================================================
// ALU Operations (Internal Control Signals, 4 bits)
// ============================================================================
`define ALU_ADD         4'b0000
`define ALU_SUB         4'b1000
`define ALU_SLL         4'b0001
`define ALU_SLT         4'b0010
`define ALU_SLTU        4'b0011
`define ALU_XOR         4'b0100
`define ALU_SRL         4'b0101
`define ALU_SRA         4'b1101
`define ALU_OR          4'b0110
`define ALU_AND         4'b0111

// ============================================================================
// M-Extension Operations (funct3 encoding)
// ============================================================================
`define M_OP_MUL        3'b000 // Multiply low 32 bits: (rs1 * rs2)[31:0]
`define M_OP_MULH       3'b001 // Multiply high signed * signed: (rs1 * rs2)[63:32]
`define M_OP_MULHSU     3'b010 // Multiply high signed * unsigned: (rs1 * rs2)[63:32]
`define M_OP_MULHU      3'b011 // Multiply high unsigned * unsigned: (rs1 * rs2)[63:32]
`define M_OP_DIV        3'b100 // Divide signed: rs1 / rs2
`define M_OP_DIVU       3'b101 // Divide unsigned: rs1 / rs2
`define M_OP_REM        3'b110 // Remainder signed: rs1 % rs2
`define M_OP_REMU       3'b111 // Remainder unsigned: rs1 % rs2

`endif // RISCV_DEFINES_SVH
