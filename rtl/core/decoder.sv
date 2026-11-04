`timescale 1ns / 1ps
`include "riscv_defines.svh"

// =============================================================================
// Module: decoder
// Description:
//   RV32IM Instruction Decoder
//
//   Supports:
//     - RV32I Register-Register operations
//     - RV32I Immediate operations
//     - Load instructions
//     - Store instructions
//     - Branch instructions
//     - RV32M Multiply/Divide extension
//
//   M-extension encoding:
//     alu_op_o[4] = 1 for RV32M operation
//   alu_op_o[4] = 0 for normal ALU operation
// =============================================================================

module decoder (
    input  logic [31:0] instr_i,

    // -------------------------------------------------------------------------
    // Raw instruction fields
    // -------------------------------------------------------------------------
    output logic [6:0]  opcode_o,
    output logic [4:0]  rd_addr_o,
    output logic [2:0]  funct3_o,
    output logic [4:0]  rs1_addr_o,
    output logic [4:0]  rs2_addr_o,
    output logic [6:0]  funct7_o,
    output logic [31:0] imm_o,

    // -------------------------------------------------------------------------
    // Control signals
    // -------------------------------------------------------------------------
    output logic        reg_write_o,
    output logic [4:0]  alu_op_o,
    output logic        alu_src_o,
    output logic        branch_en_o,
    output logic        mem_read_o,
    output logic        mem_write_o,
    output logic        wb_sel_o
);

    // =========================================================================
    // 1. INSTRUCTION FIELD EXTRACTION
    // =========================================================================

    assign opcode_o   = instr_i[6:0];
    assign rd_addr_o  = instr_i[11:7];
    assign funct3_o   = instr_i[14:12];
    assign rs1_addr_o = instr_i[19:15];
    assign rs2_addr_o = instr_i[24:20];
    assign funct7_o   = instr_i[31:25];

    // =========================================================================
    // 2. IMMEDIATE GENERATION
    // =========================================================================

    logic [31:0] imm_i;
    logic [31:0] imm_s;
    logic [31:0] imm_b;
    logic [31:0] imm_u;
    logic [31:0] imm_j;

    // I-type immediate
    assign imm_i = {
        {20{instr_i[31]}},
        instr_i[31:20]
    };

    // S-type immediate
    assign imm_s = {
        {20{instr_i[31]}},
        instr_i[31:25],
        instr_i[11:7]
    };

    // B-type immediate
    assign imm_b = {
        {19{instr_i[31]}},
        instr_i[31],
        instr_i[7],
        instr_i[30:25],
        instr_i[11:8],
        1'b0
    };

    // U-type immediate
    assign imm_u = {
        instr_i[31:12],
        12'b0
    };

    // J-type immediate
    assign imm_j = {
        {11{instr_i[31]}},
        instr_i[31],
        instr_i[19:12],
        instr_i[20],
        instr_i[30:21],
        1'b0
    };

    // =========================================================================
    // 3. IMMEDIATE SELECTION
    // =========================================================================

    always_comb begin

        imm_o = 32'b0;

        case (opcode_o)

            `OPCODE_LUI,
            `OPCODE_AUIPC:
                imm_o = imm_u;

            `OPCODE_JAL:
                imm_o = imm_j;

            `OPCODE_JALR,
            `OPCODE_LOAD,
            `OPCODE_OP_IMM:
                imm_o = imm_i;

            `OPCODE_BRANCH:
                imm_o = imm_b;

            `OPCODE_STORE:
                imm_o = imm_s;

            default:
                imm_o = 32'b0;

        endcase

    end

    // =========================================================================
    // 4. MAIN CONTROL DECODER
    // =========================================================================

    always_comb begin

        // ---------------------------------------------------------------------
        // Safe default values
        // ---------------------------------------------------------------------

        reg_write_o = 1'b0;
        alu_src_o   = 1'b0;
        branch_en_o = 1'b0;
        mem_read_o  = 1'b0;
        mem_write_o = 1'b0;
        wb_sel_o    = 1'b0;

        // Default ALU operation
        alu_op_o    = {1'b0, `ALU_ADD};

        // ---------------------------------------------------------------------
        // Decode opcode
        // ---------------------------------------------------------------------

        case (opcode_o)

            // =================================================================
            // R-TYPE
            //
            // RV32I:
            // ADD
            // SUB
            // SLL
            // SLT
            // SLTU
            // XOR
            // SRL
            // SRA
            // OR
            // AND
            //
            // RV32M:
            // MUL
            // MULH
            // MULHSU
            // MULHU
            // DIV
            // DIVU
            // REM
            // REMU
            // =================================================================

            `OPCODE_OP: begin

                reg_write_o = 1'b1;
                alu_src_o   = 1'b0;

                // -------------------------------------------------------------
                // RV32M detection
                //
                // Standard RV32M uses:
                // funct7 = 0000001
                // -------------------------------------------------------------

                if (funct7_o == `FUNCT7_M_EXT) begin

                    // M-extension operation
                    //
                    // 5-bit encoding:
                    // bit [4] = M-extension indicator
                    // bits[3:0] = operation
                    //
                    // We use:
                    // 10000 + funct3
                    //
                    // Example:
                    // MUL  -> 10000
                    // DIV  -> 10100
                    // REM  -> 10110

                    alu_op_o = {2'b10, funct3_o};

                end

                // -------------------------------------------------------------
                // RV32I operation
                // -------------------------------------------------------------

                else begin

                    case (funct3_o)

                        // ADD / SUB
                        3'b000: begin

                            if (funct7_o == `FUNCT7_ALT)
                                alu_op_o = {1'b0, `ALU_SUB};
                            else
                                alu_op_o = {1'b0, `ALU_ADD};

                        end

                        // SLL
                        3'b001:
                            alu_op_o = {1'b0, `ALU_SLL};

                        // SLT
                        3'b010:
                            alu_op_o = {1'b0, `ALU_SLT};

                        // SLTU
                        3'b011:
                            alu_op_o = {1'b0, `ALU_SLTU};

                        // XOR
                        3'b100:
                            alu_op_o = {1'b0, `ALU_XOR};

                        // SRL / SRA
                        3'b101: begin

                            if (funct7_o == `FUNCT7_ALT)
                                alu_op_o = {1'b0, `ALU_SRA};
                            else
                                alu_op_o = {1'b0, `ALU_SRL};

                        end

                        // OR
                        3'b110:
                            alu_op_o = {1'b0, `ALU_OR};

                        // AND
                        3'b111:
                            alu_op_o = {1'b0, `ALU_AND};

                        default:
                            alu_op_o = {1'b0, `ALU_ADD};

                    endcase

                end

            end

            // =================================================================
            // I-TYPE ALU OPERATIONS
            // =================================================================

            `OPCODE_OP_IMM: begin

                reg_write_o = 1'b1;
                alu_src_o   = 1'b1;

                case (funct3_o)

                    // ADDI
                    3'b000:
                        alu_op_o = {1'b0, `ALU_ADD};

                    // SLLI
                    3'b001:
                        alu_op_o = {1'b0, `ALU_SLL};

                    // SLTI
                    3'b010:
                        alu_op_o = {1'b0, `ALU_SLT};

                    // SLTIU
                    3'b011:
                        alu_op_o = {1'b0, `ALU_SLTU};

                    // XORI
                    3'b100:
                        alu_op_o = {1'b0, `ALU_XOR};

                    // SRLI / SRAI
                    3'b101: begin

                        if (funct7_o[5])
                            alu_op_o = {1'b0, `ALU_SRA};
                        else
                            alu_op_o = {1'b0, `ALU_SRL};

                    end

                    // ORI
                    3'b110:
                        alu_op_o = {1'b0, `ALU_OR};

                    // ANDI
                    3'b111:
                        alu_op_o = {1'b0, `ALU_AND};

                    default:
                        alu_op_o = {1'b0, `ALU_ADD};

                endcase

            end

            // =================================================================
            // LOAD
            //
            // LB
            // LH
            // LW
            // LBU
            // LHU
            //
            // Address:
            // rs1 + immediate
            // =================================================================

            `OPCODE_LOAD: begin

                reg_write_o = 1'b1;
                alu_src_o   = 1'b1;

                mem_read_o  = 1'b1;
                mem_write_o = 1'b0;

                wb_sel_o    = 1'b1;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

            // =================================================================
            // STORE
            //
            // SB
            // SH
            // SW
            //
            // Address:
            // rs1 + immediate
            // =================================================================

            `OPCODE_STORE: begin

                reg_write_o = 1'b0;
                alu_src_o   = 1'b1;

                mem_read_o  = 1'b0;
                mem_write_o = 1'b1;

                wb_sel_o    = 1'b0;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

            // =================================================================
            // BRANCH
            //
            // BEQ
            // BNE
            // BLT
            // BGE
            // BLTU
            // BGEU
            //
            // Current CPU branch comparison is handled using ALU zero logic.
            // =================================================================

            `OPCODE_BRANCH: begin

                reg_write_o = 1'b0;
                alu_src_o   = 1'b0;

                branch_en_o = 1'b1;

                mem_read_o  = 1'b0;
                mem_write_o = 1'b0;

                wb_sel_o    = 1'b0;

                alu_op_o    = {1'b0, `ALU_SUB};

            end

            // =================================================================
            // LUI
            //
            // Immediate is U-type.
            // =================================================================

            `OPCODE_LUI: begin

                reg_write_o = 1'b1;
                alu_src_o   = 1'b1;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

            // =================================================================
            // AUIPC
            //
            // Immediate is U-type.
            // =================================================================

            `OPCODE_AUIPC: begin

                reg_write_o = 1'b1;
                alu_src_o   = 1'b1;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

            // =================================================================
            // JAL
            // =================================================================

            `OPCODE_JAL: begin

                reg_write_o = 1'b1;
                alu_src_o   = 1'b1;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

            // =================================================================
            // JALR
            // =================================================================

            `OPCODE_JALR: begin

                reg_write_o = 1'b1;
                alu_src_o   = 1'b1;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

            // =================================================================
            // SYSTEM
            // =================================================================

            `OPCODE_SYSTEM: begin

                reg_write_o = 1'b0;
                alu_src_o   = 1'b0;

                branch_en_o = 1'b0;

                mem_read_o  = 1'b0;
                mem_write_o = 1'b0;

                wb_sel_o    = 1'b0;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

            // =================================================================
            // CUSTOM SIMD OPCODE
            //
            // SIMD instructions are decoded separately inside riscv_core.
            // Therefore decoder provides safe defaults here.
            // =================================================================

            `OPCODE_CUSTOM_0: begin

                // -------------------------------------------------------------
                // SIMD computational operations write their scalar result
                // back to the CPU register file.
                //
                // VMAC8  = funct3 000
                // VMAC16 = funct3 001
                // VDOT8  = funct3 010
                // VDOT16 = funct3 011
                //
                // VCLR/VWR/VRD/other VRF operations do not write a CPU GPR.
                // -------------------------------------------------------------
                reg_write_o = (funct3_o <= 3'b011);

                alu_src_o   = 1'b0;

                branch_en_o = 1'b0;

                mem_read_o  = 1'b0;
                mem_write_o = 1'b0;

                wb_sel_o    = 1'b0;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

            // =================================================================
            // DEFAULT
            // =================================================================

            default: begin

                reg_write_o = 1'b0;
                alu_src_o   = 1'b0;
                branch_en_o = 1'b0;
                mem_read_o  = 1'b0;
                mem_write_o = 1'b0;
                wb_sel_o    = 1'b0;

                alu_op_o    = {1'b0, `ALU_ADD};

            end

        endcase

    end

endmodule
