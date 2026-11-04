`timescale 1ns / 1ps
`include "riscv_defines.svh"
`include "simd_defines.svh"

// ============================================================================
// Module: riscv_core
//
// RV32IM 5-stage pipelined processor
//
// Pipeline:
//   IF -> ID -> EX -> MEM -> WB
//
// Memory interface:
//   The EX/MEM register is frozen while a data-cache transaction is active.
//   A memory request is issued exactly once.
//   The pipeline advances only after the cache response is received.
//
// ============================================================================

module riscv_core (

    input  logic        clk,
    input  logic        rst_n,

    // ================================================================
    // INSTRUCTION MEMORY
    // ================================================================

    output logic [31:0] imem_addr_o,
    input  logic [31:0] imem_rdata_i,

    // ================================================================
    // DATA CACHE
    // ================================================================

    output logic [31:0] dmem_addr_o,
    output logic [31:0] dmem_wdata_o,

    output logic        dmem_read_en_o,
    output logic        dmem_write_en_o,

    input  logic [31:0] dmem_rdata_i,

    input  logic        dmem_req_ready_i,
    input  logic        dmem_resp_valid_i
);

    // ========================================================================
    // PIPELINE CONTROL
    // ========================================================================

    logic stall_if;
    logic stall_id;
    logic stall_ex;
    logic stall_mem;
    logic flush_id;

    logic dcache_stall;

    // Outstanding data-cache transaction.
    logic mem_wait_q;

    logic dmem_active_mem;

    // ========================================================================
    // IF STAGE
    // ========================================================================

    logic [31:0] pc_if;
    logic [31:0] next_pc_if;

    logic branch_taken;
    logic jump_taken;

    logic [31:0] branch_target_addr;
    logic control_transfer;

    assign control_transfer =
        branch_taken | jump_taken;

    assign next_pc_if =
        control_transfer ?
        branch_target_addr :
        (pc_if + 32'd4);

    assign imem_addr_o = pc_if;

    // ========================================================================
    // PROGRAM COUNTER
    // ========================================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin
            pc_if <= 32'b0;
        end

        else if (!stall_if) begin
            pc_if <= next_pc_if;
        end

    end

    // ========================================================================
    // IF / ID PIPELINE REGISTER
    // ========================================================================

    logic [31:0] pc_id;
    logic [31:0] instr_id;

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            pc_id    <= 32'b0;
            instr_id <= 32'h00000013;

        end

        else if (control_transfer && !stall_if) begin

            pc_id    <= 32'b0;
            instr_id <= 32'h00000013;

        end

        else if (!stall_if) begin

            pc_id    <= pc_if;
            instr_id <= imem_rdata_i;

        end

    end

    // ========================================================================
    // ID STAGE
    // ========================================================================

    logic [6:0] opcode_id;
    logic [4:0] rs1_addr_id;
    logic [4:0] rs2_addr_id;
    logic [4:0] rd_addr_id;

    logic [2:0] funct3_id;
    logic [6:0] funct7_id;

    logic [31:0] rs1_data_id;
    logic [31:0] rs2_data_id;

    logic [31:0] imm_id;

    logic [4:0] alu_op_id;

    logic reg_write_id;
    logic alu_src_id;

    logic branch_en_id;

    logic mem_read_id;
    logic mem_write_id;

    logic wb_sel_id;

    logic m_en_id;
    logic [2:0] m_op_id;

    logic simd_en_id;
    logic jump_en_id;

    // ========================================================================
    // WB SIGNALS
    // ========================================================================

    logic [4:0]  wb_addr_wb;
    logic [31:0] wb_data_wb;
    logic        wb_en_wb;

    // ========================================================================
    // DECODER
    // ========================================================================

    decoder u_decoder (

        .instr_i     (instr_id),

        .opcode_o    (opcode_id),
        .rd_addr_o   (rd_addr_id),
        .funct3_o    (funct3_id),
        .rs1_addr_o  (rs1_addr_id),
        .rs2_addr_o  (rs2_addr_id),
        .funct7_o    (funct7_id),
        .imm_o       (imm_id),

        .reg_write_o (reg_write_id),
        .alu_op_o    (alu_op_id),
        .alu_src_o   (alu_src_id),

        .branch_en_o (branch_en_id),

        .mem_read_o  (mem_read_id),
        .mem_write_o (mem_write_id),

        .wb_sel_o    (wb_sel_id)
    );

    // ========================================================================
    // ADDITIONAL OPCODE DECODING
    // ========================================================================

    assign jump_en_id =
        (opcode_id == 7'h6f) ||
        (opcode_id == 7'h67);

    assign simd_en_id =
        (opcode_id == 7'b0001011);

    assign m_en_id =
        alu_op_id[4];

    assign m_op_id =
        alu_op_id[2:0];

    // ========================================================================
    // REGISTER FILE
    // ========================================================================

    regfile u_regfile (

        .clk        (clk),
        .rst_n      (rst_n),

        .rs1_addr_i (rs1_addr_id),
        .rs1_data_o (rs1_data_id),

        .rs2_addr_i (rs2_addr_id),
        .rs2_data_o (rs2_data_id),

        .rd_addr_i  (wb_addr_wb),
        .rd_data_i  (wb_data_wb),

        .we_i       (wb_en_wb)
    );

    // ========================================================================
    // ID / EX PIPELINE
    // ========================================================================

    logic [31:0] pc_ex;

    logic [31:0] rs1_data_ex;
    logic [31:0] rs2_data_ex;

    logic [31:0] imm_ex;

    logic [4:0] rs1_addr_ex;
    logic [4:0] rs2_addr_ex;
    logic [4:0] rd_addr_ex;

    logic [2:0] funct3_ex;
    logic [6:0] funct7_ex;

    logic [4:0] alu_op_ex;

    logic reg_write_ex;
    logic alu_src_ex;

    logic branch_en_ex;
    logic jump_en_ex;

    logic mem_read_ex;
    logic mem_write_ex;

    logic wb_sel_ex;

    logic m_en_ex;
    logic [2:0] m_op_ex;

    logic simd_en_ex;

    // ========================================================================
    // ITERATIVE RV32M DIVIDER CONTROL
    // ========================================================================

    logic hazard_stall_if;
    logic hazard_stall_id;
    logic hazard_stall_ex;
    logic hazard_stall_mem;

    logic m_div_start;
    logic m_div_stall;
    logic m_busy_ex;
    logic m_done_ex;

    // DIV/DIVU/REM/REMU are funct3[2] = 1.
    // Start once when the M-operation enters EX.
    assign m_div_start =
        m_en_ex &&
        m_op_ex[2] &&
        !m_busy_ex &&
        !m_done_ex;

    // Hold the pipeline while the iterative divider is running.
    assign m_div_stall =
        m_en_ex &&
        m_op_ex[2] &&
        !m_done_ex;

    // Final stall signals = normal hazards/cache stall + divider stall.
    assign stall_if  = hazard_stall_if  | m_div_stall;
    assign stall_id  = hazard_stall_id  | m_div_stall;
    assign stall_ex  = hazard_stall_ex  | m_div_stall;
    assign stall_mem = hazard_stall_mem | m_div_stall;

    // ========================================================================
    // HAZARD UNIT
    // ========================================================================

    hazard_unit u_hazard (

        .id_ex_mem_read_i (mem_read_ex),
        .id_ex_rd_addr_i  (rd_addr_ex),

        .if_id_rs1_addr_i (rs1_addr_id),
        .if_id_rs2_addr_i (rs2_addr_id),

        .branch_taken_i   (control_transfer),
        .dcache_stall_i   (dcache_stall),

        .stall_if_o       (hazard_stall_if),
        .stall_id_o       (hazard_stall_id),
        .stall_ex_o       (hazard_stall_ex),
        .stall_mem_o      (hazard_stall_mem),

        .flush_id_o       (flush_id)
    );

    // ========================================================================
    // WB -> ID BYPASS
    // ========================================================================

    logic [31:0] rs1_data_id_bypass;
    logic [31:0] rs2_data_id_bypass;

    always_comb begin

        if (wb_en_wb &&
            (wb_addr_wb != 5'b0) &&
            (wb_addr_wb == rs1_addr_id)) begin

            rs1_data_id_bypass = wb_data_wb;

        end

        else begin

            rs1_data_id_bypass = rs1_data_id;

        end


        if (wb_en_wb &&
            (wb_addr_wb != 5'b0) &&
            (wb_addr_wb == rs2_addr_id)) begin

            rs2_data_id_bypass = wb_data_wb;

        end

        else begin

            rs2_data_id_bypass = rs2_data_id;

        end

    end

    // ========================================================================
    // ID / EX PIPELINE REGISTER
    // ========================================================================
    //
    // IMPORTANT PIPELINE FIX:
    //
    // A data-cache transaction has higher priority than a load-use bubble.
    //
    // Example:
    //
    //     LW  x3, 0(x1)
    //     LW  x4, 0(x1)
    //
    // While LW x3 is waiting for the D-cache response, the complete
    // pipeline must remain frozen.  The load-use hazard may also be
    // detected because the instruction behind it depends on x3.
    //
    // Therefore:
    //
    //     1. dcache_stall  -> HOLD ID/EX
    //     2. flush_id      -> INSERT BUBBLE
    //     3. normal       -> LOAD ID INTO EX
    //
    // Previously flush_id had priority over dcache_stall. That could
    // erase the instruction currently being held while a cache request
    // was outstanding, causing the later LW x4 to disappear.
    //
    // ========================================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            pc_ex <= 32'b0;

            rs1_data_ex <= 32'b0;
            rs2_data_ex <= 32'b0;

            imm_ex <= 32'b0;

            rs1_addr_ex <= 5'b0;
            rs2_addr_ex <= 5'b0;
            rd_addr_ex  <= 5'b0;

            funct3_ex <= 3'b0;
            funct7_ex <= 7'b0;

            alu_op_ex <= 5'b0;

            reg_write_ex <= 1'b0;
            alu_src_ex   <= 1'b0;

            branch_en_ex <= 1'b0;
            jump_en_ex   <= 1'b0;

            mem_read_ex  <= 1'b0;
            mem_write_ex <= 1'b0;

            wb_sel_ex <= 1'b0;

            m_en_ex <= 1'b0;
            m_op_ex <= 3'b0;

            simd_en_ex <= 1'b0;

        end

        // ------------------------------------------------------------
        // CACHE STALL HAS HIGHEST PRIORITY.
        //
        // The instruction already in EX must remain there while the
        // memory transaction in MEM is waiting for its response.
        // ------------------------------------------------------------
        else if (dcache_stall) begin

            pc_ex <= pc_ex;

            rs1_data_ex <= rs1_data_ex;
            rs2_data_ex <= rs2_data_ex;

            imm_ex <= imm_ex;

            rs1_addr_ex <= rs1_addr_ex;
            rs2_addr_ex <= rs2_addr_ex;
            rd_addr_ex  <= rd_addr_ex;

            funct3_ex <= funct3_ex;
            funct7_ex <= funct7_ex;

            alu_op_ex <= alu_op_ex;

            reg_write_ex <= reg_write_ex;
            alu_src_ex   <= alu_src_ex;

            branch_en_ex <= branch_en_ex;
            jump_en_ex   <= jump_en_ex;

            mem_read_ex  <= mem_read_ex;
            mem_write_ex <= mem_write_ex;

            wb_sel_ex <= wb_sel_ex;

            m_en_ex <= m_en_ex;
            m_op_ex <= m_op_ex;

            simd_en_ex <= simd_en_ex;

        end

        // ------------------------------------------------------------
        // LOAD-USE / CONTROL FLUSH.
        //
        // The instruction in ID is prevented from entering EX.
        // The previous load is allowed to continue.
        // ------------------------------------------------------------
        else if (flush_id) begin

            pc_ex <= 32'b0;

            rs1_data_ex <= 32'b0;
            rs2_data_ex <= 32'b0;

            imm_ex <= 32'b0;

            rs1_addr_ex <= 5'b0;
            rs2_addr_ex <= 5'b0;
            rd_addr_ex  <= 5'b0;

            funct3_ex <= 3'b0;
            funct7_ex <= 7'b0;

            alu_op_ex <= 5'b0;

            reg_write_ex <= 1'b0;
            alu_src_ex   <= 1'b0;

            branch_en_ex <= 1'b0;
            jump_en_ex   <= 1'b0;

            mem_read_ex  <= 1'b0;
            mem_write_ex <= 1'b0;

            wb_sel_ex <= 1'b0;

            m_en_ex <= 1'b0;
            m_op_ex <= 3'b0;

            simd_en_ex <= 1'b0;

        end

        // ------------------------------------------------------------
        // NORMAL ID -> EX TRANSFER
        // ------------------------------------------------------------
        else if (!stall_id) begin

            pc_ex <= pc_id;

            rs1_data_ex <= rs1_data_id_bypass;
            rs2_data_ex <= rs2_data_id_bypass;

            imm_ex <= imm_id;

            rs1_addr_ex <= rs1_addr_id;
            rs2_addr_ex <= rs2_addr_id;
            rd_addr_ex  <= rd_addr_id;

            funct3_ex <= funct3_id;
            funct7_ex <= funct7_id;

            alu_op_ex <= alu_op_id;

            reg_write_ex <= reg_write_id;
            alu_src_ex   <= alu_src_id;

            branch_en_ex <= branch_en_id;
            jump_en_ex   <= jump_en_id;

            mem_read_ex  <= mem_read_id;
            mem_write_ex <= mem_write_id;

            wb_sel_ex <= wb_sel_id;

            m_en_ex <= m_en_id;
            m_op_ex <= m_op_id;

            simd_en_ex <= simd_en_id;

        end

    end


// ========================================================================
    // EX STAGE
    // ========================================================================

    logic [1:0] forward_a;
    logic [1:0] forward_b;

    logic [31:0] alu_operand_a;
    logic [31:0] alu_operand_b_fwd;
    logic [31:0] alu_operand_b;

    logic [31:0] alu_result_ex;

    logic alu_zero;

    logic [31:0] m_result_ex;

    logic [31:0] ex_result;

    // ========================================================================
    // EX / MEM
    // ========================================================================

    logic [31:0] alu_result_mem;
    logic [31:0] write_data_mem;

    logic [4:0] rd_addr_mem;

    logic reg_write_mem;

    logic mem_read_mem;
    logic mem_write_mem;

    logic wb_sel_mem;

    // ========================================================================
    // MEM / WB PIPELINE REGISTER
    //
    // Captures the result of the instruction leaving MEM stage.
    // For loads, mem_rdata_wb receives the D-cache response.
    // For ALU/M instructions, alu_result_wb receives the EX result.
    // ========================================================================

    logic [31:0] alu_result_wb;
    logic [31:0] mem_rdata_wb;

    logic [4:0]  rd_addr_wb;
    logic        reg_write_wb;
    logic        wb_sel_wb;

    logic [31:0] link_value_wb;
    logic        jump_en_wb;

    // ========================================================================
    // WRITEBACK DATA MUX
    // ========================================================================

    always_comb begin

        if (jump_en_wb)
            wb_data_wb = link_value_wb;

        else if (wb_sel_wb)
            wb_data_wb = mem_rdata_wb;

        else
            wb_data_wb = alu_result_wb;

    end

    assign wb_addr_wb = rd_addr_wb;
    assign wb_en_wb   = reg_write_wb;

    // ========================================================================
    // FORWARDING UNIT
    // ========================================================================

    forwarding_unit u_forwarding (

        .id_ex_rs1_addr_i   (rs1_addr_ex),
        .id_ex_rs2_addr_i   (rs2_addr_ex),

        .ex_mem_reg_write_i (reg_write_mem),
        .ex_mem_rd_addr_i   (rd_addr_mem),
        .ex_mem_mem_read_i  (mem_read_mem),

        .mem_wb_reg_write_i (wb_en_wb),
        .mem_wb_rd_addr_i   (wb_addr_wb),

        .forward_a_o        (forward_a),
        .forward_b_o        (forward_b)
    );

    // ========================================================================
    // FORWARDING MUX A
    // ========================================================================

    always_comb begin

        case (forward_a)

            2'b00:
                alu_operand_a = rs1_data_ex;

            2'b01:
                alu_operand_a = wb_data_wb;

            2'b10:
                alu_operand_a = alu_result_mem;

            default:
                alu_operand_a = rs1_data_ex;

        endcase

    end

    // ========================================================================
    // FORWARDING MUX B
    // ========================================================================

    always_comb begin

        case (forward_b)

            2'b00:
                alu_operand_b_fwd = rs2_data_ex;

            2'b01:
                alu_operand_b_fwd = wb_data_wb;

            2'b10:
                alu_operand_b_fwd = alu_result_mem;

            default:
                alu_operand_b_fwd = rs2_data_ex;

        endcase

    end

    // ========================================================================
    // ALU OPERAND B
    // ========================================================================

    assign alu_operand_b =
        alu_src_ex ?
        imm_ex :
        alu_operand_b_fwd;

    // ========================================================================
    // ALU
    // ========================================================================

    alu u_alu (

        .operand_a_i  (alu_operand_a),
        .operand_b_i  (alu_operand_b),

        .alu_op_i     (alu_op_ex[3:0]),

        .alu_result_o (alu_result_ex),
        .zero_o       (alu_zero)
    );

    // ========================================================================
    // RV32M
    // ========================================================================

    m_extension u_m_extension (

        .clk         (clk),
        .rst_n       (rst_n),

        .operand_a_i (alu_operand_a),
        .operand_b_i (alu_operand_b_fwd),

        .m_op_i      (m_op_ex),
        .m_en_i      (m_en_ex),
        .start_i     (m_div_start),

        .m_result_o  (m_result_ex),
        .busy_o      (m_busy_ex),
        .done_o      (m_done_ex)
    );

    // ========================================================================
    // SIMD
    // ========================================================================

    logic [31:0] simd_scalar_result_ex;
    logic [63:0] simd_vector_result_ex;

    logic [3:0] simd_overflow_ex;
    logic [3:0] simd_zero_ex;

    logic simd_busy_ex;

    simd_accelerator_top u_simd_accelerator (

        .clk             (clk),
        .rst_n           (rst_n),

        .req_valid_i     (simd_en_ex),

        .req_ready_o     (),

        .req_funct3_i    (funct3_ex),
        .req_funct7_i    (funct7_ex),

        .req_vs1_i       (rs1_addr_ex[3:0]),
        .req_vs2_i       (rs2_addr_ex[3:0]),
        .req_vd_i        (rd_addr_ex[3:0]),

        .req_lane_sel_i  (imm_ex[1:0]),

        .use_scalar_in_i (funct7_ex[4]),

        .scalar_in1_i    (alu_operand_a),
        .scalar_in2_i    (alu_operand_b_fwd),

        .resp_valid_o    (),

        .resp_scalar_o   (simd_scalar_result_ex),
        .resp_vector_o   (simd_vector_result_ex),

        .overflow_vec_o  (simd_overflow_ex),
        .zero_vec_o      (simd_zero_ex),

        .busy_o          (simd_busy_ex)
    );

    // ========================================================================
    // EX RESULT
    // ========================================================================

    always_comb begin

        if (simd_en_ex)
            ex_result = simd_scalar_result_ex;

        else if (m_en_ex)
            ex_result = m_result_ex;

        else
            ex_result = alu_result_ex;

    end

    // ========================================================================
    // BRANCH / JUMP
    // ========================================================================

    assign branch_target_addr =
        pc_ex + imm_ex;

    assign branch_taken =
        branch_en_ex & alu_zero;

    assign jump_taken =
        jump_en_ex;

    // ========================================================================
    // LINK VALUE
    // ========================================================================

    logic [31:0] link_value_ex;

    assign link_value_ex =
        pc_ex + 32'd4;

    // ========================================================================
    // EX / MEM PIPELINE REGISTER
    // ========================================================================

    logic [31:0] link_value_mem;
    logic jump_en_mem;

    // ========================================================================
    // EX / MEM PIPELINE REGISTER
    // ========================================================================
    //
    // Transfers the completed EX-stage instruction into MEM stage.
    //
    // When the D-cache stalls, these registers MUST hold their values.
    // This keeps the memory instruction stable until its request/response
    // transaction has completed.
    // ========================================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            alu_result_mem <= 32'b0;
            write_data_mem <= 32'b0;

            rd_addr_mem    <= 5'b0;
            reg_write_mem  <= 1'b0;

            mem_read_mem   <= 1'b0;
            mem_write_mem  <= 1'b0;

            wb_sel_mem     <= 1'b0;

            link_value_mem <= 32'b0;
            jump_en_mem    <= 1'b0;

        end

        else if (!stall_ex) begin

            alu_result_mem <= ex_result;

            write_data_mem <= alu_operand_b_fwd;

            rd_addr_mem    <= rd_addr_ex;

            reg_write_mem  <= reg_write_ex;

            mem_read_mem   <= mem_read_ex;
            mem_write_mem  <= mem_write_ex;

            wb_sel_mem     <= wb_sel_ex;

            link_value_mem <= link_value_ex;
            jump_en_mem    <= jump_en_ex;

        end

        // When stall_ex = 1, hold the complete EX/MEM transaction.
        // No assignments are required here.

    end

    // ========================================================================
// MEM / WB PIPELINE REGISTER
// ========================================================================
//
// FIX:
// The D-cache response can arrive in a cycle where mem_read_mem has
// already changed to 0. Therefore we MUST NOT use mem_read_mem alone
// to detect a completed load.
//
// Correct response condition:
//
//     mem_wait_q && dmem_resp_valid_i
//
// This identifies an outstanding memory transaction that has now
// completed, allowing the returned data to reach the WB stage.
//
// ========================================================================




    // ========================================================================
    // MEM / WB PIPELINE REGISTER
    // ========================================================================
    //
    // This register captures the instruction/result leaving MEM stage.
    //
    // For a load:
    //     dmem_resp_valid_i = 1
    //     dmem_rdata_i contains the loaded data
    //     wb_sel_mem = 1
    //     therefore wb_data_wb = mem_rdata_wb
    //
    // For ALU/M/SIMD:
    //     wb_sel_mem = 0
    //     therefore wb_data_wb = alu_result_wb
    //
    // The register is updated only when the MEM stage is allowed to
    // advance. A stalled D-cache transaction therefore cannot overwrite
    // the instruction waiting for its response.
    // ========================================================================

    

    // ========================================================================
    // PENDING MEMORY TRANSACTION METADATA
    // ========================================================================
    //
    // A D-cache request can take several cycles to return.
    //
    // Therefore we cannot depend on the CURRENT EX/MEM control signals
    // when the response arrives.
    //
    // These registers remember the instruction that generated the
    // outstanding memory request.
    //
    // Example:
    //
    //     LW x4, 0(x1)
    //
    // request accepted
    //       |
    //       +--> mem_pending_rd_q = x4
    //       |
    //       +--> mem_pending_wb_sel_q = 1
    //       |
    //       +--> mem_pending_reg_write_q = 1
    //       |
    //       v
    // response arrives later
    //       |
    //       +--> WB writes returned data into x4
    //
    // ========================================================================

    logic        mem_pending_read_q;
    
    logic [4:0]  mem_pending_rd_q;
    logic        mem_pending_reg_write_q;
    logic        mem_pending_wb_sel_q;
    logic [31:0] mem_pending_alu_result_q;
    logic [31:0] mem_pending_link_value_q;
    logic        mem_pending_jump_en_q;

    // ========================================================================
    // MEM / WB PIPELINE REGISTER
    // ========================================================================
    //
    // IMPORTANT FIX:
    //
    // Do NOT use the live mem_read_mem / rd_addr_mem control signals
    // to identify a completed cache transaction.
    //
    // The EX/MEM stage may already contain another instruction when
    // the D-cache response arrives.
    //
    // Instead:
    //
    //   1. At request acceptance, save the memory instruction metadata.
    //   2. Wait for mem_wait_q && dmem_resp_valid_i.
    //   3. Use the SAVED metadata for write-back.
    //
    // This fixes the LW x4 -> dependent ADD x5 failure.
    //
    // ========================================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            // ------------------------------
            // Normal MEM/WB registers
            // ------------------------------
            alu_result_wb <= 32'b0;
            mem_rdata_wb  <= 32'b0;

            rd_addr_wb    <= 5'b0;
            reg_write_wb  <= 1'b0;
            wb_sel_wb     <= 1'b0;

            link_value_wb <= 32'b0;
            jump_en_wb    <= 1'b0;

            // ------------------------------
            // Pending memory transaction
            // ------------------------------
            mem_pending_read_q       <= 1'b0;
            
            mem_pending_rd_q         <= 5'b0;
            mem_pending_reg_write_q  <= 1'b0;
            mem_pending_wb_sel_q     <= 1'b0;
            mem_pending_alu_result_q <= 32'b0;
            mem_pending_link_value_q <= 32'b0;
            mem_pending_jump_en_q    <= 1'b0;

        end

        else begin

            // ================================================================
            // CASE 1
            //
            // Outstanding D-cache transaction has completed.
            //
            // IMPORTANT:
            // Use mem_pending_* registers here.
            // Do NOT use live mem_read_mem / rd_addr_mem control information.
            // ================================================================

            if (mem_wait_q && dmem_resp_valid_i) begin

                alu_result_wb <= mem_pending_alu_result_q;

                // Returned D-cache data belongs to the pending LOAD.
                if (mem_pending_read_q)
                    mem_rdata_wb <= dmem_rdata_i;
                else
                    mem_rdata_wb <= 32'b0;

                // Restore destination/control information belonging
                // to the completed memory instruction.
                rd_addr_wb   <= mem_pending_rd_q;
                reg_write_wb <= mem_pending_reg_write_q;
                wb_sel_wb    <= mem_pending_wb_sel_q;

                link_value_wb <= mem_pending_link_value_q;
                jump_en_wb    <= mem_pending_jump_en_q;

                // Outstanding transaction is now complete.
                mem_pending_read_q  <= 1'b0;
                

            end

            // ================================================================
            // CASE 2
            //
            // Memory request is still outstanding.
            //
            // Hold WB contents.
            // ================================================================

            else if (mem_wait_q) begin

                alu_result_wb <= alu_result_wb;
                mem_rdata_wb  <= mem_rdata_wb;

                rd_addr_wb    <= rd_addr_wb;
                reg_write_wb  <= reg_write_wb;
                wb_sel_wb     <= wb_sel_wb;

                link_value_wb <= link_value_wb;
                jump_en_wb    <= jump_en_wb;

                // Pending metadata also remains unchanged.

            end

            // ================================================================
            // CASE 3
            //
            // A new memory request has just been accepted by the D-cache.
            //
            // Save EVERYTHING required to complete the instruction later.
            // ================================================================

            else if (
                dmem_active_mem &&
                !mem_wait_q &&
                dmem_req_ready_i
            ) begin

                mem_pending_read_q  <= mem_read_mem;
                

                mem_pending_rd_q <= rd_addr_mem;

                mem_pending_reg_write_q <= reg_write_mem;
                mem_pending_wb_sel_q    <= wb_sel_mem;

                mem_pending_alu_result_q <= alu_result_mem;

                mem_pending_link_value_q <= link_value_mem;
                mem_pending_jump_en_q    <= jump_en_mem;

                // Do NOT overwrite MEM/WB with incomplete memory data.
                alu_result_wb <= alu_result_wb;
                mem_rdata_wb  <= mem_rdata_wb;

                rd_addr_wb    <= rd_addr_wb;
                reg_write_wb  <= reg_write_wb;
                wb_sel_wb     <= wb_sel_wb;

                link_value_wb <= link_value_wb;
                jump_en_wb    <= jump_en_wb;

            end

            // ================================================================
            // CASE 4
            //
            // Normal non-memory instruction.
            //
            // ALU / M-extension / SIMD / branch / jump instructions
            // advance normally into WB.
            // ================================================================

            else if (!dmem_active_mem && !dcache_stall) begin

                alu_result_wb <= alu_result_mem;
                mem_rdata_wb  <= 32'b0;

                rd_addr_wb    <= rd_addr_mem;
                reg_write_wb  <= reg_write_mem;
                wb_sel_wb     <= wb_sel_mem;

                link_value_wb <= link_value_mem;
                jump_en_wb    <= jump_en_mem;

            end

            // ================================================================
            // CASE 5
            //
            // Otherwise hold WB state.
            // ================================================================

            else begin

                alu_result_wb <= alu_result_wb;
                mem_rdata_wb  <= mem_rdata_wb;

                rd_addr_wb    <= rd_addr_wb;
                reg_write_wb  <= reg_write_wb;
                wb_sel_wb     <= wb_sel_wb;

                link_value_wb <= link_value_wb;
                jump_en_wb    <= jump_en_wb;

            end

        end

    end


    // ========================================================================
    // MEMORY STAGE
    // ========================================================================

    // ========================================================================
// MEMORY STAGE
// ========================================================================

assign dmem_active_mem =
    mem_read_mem |
    mem_write_mem;


// ------------------------------------------------------------------------
// Outstanding D-cache transaction tracking
//
// mem_wait_q = 0 : no request has been accepted yet
// mem_wait_q = 1 : request was accepted, waiting for response
// ------------------------------------------------------------------------

always_ff @(posedge clk or negedge rst_n) begin

    if (!rst_n) begin

        mem_wait_q <= 1'b0;

    end
    else begin

        // Response completed the outstanding transaction.
        if (mem_wait_q && dmem_resp_valid_i) begin

            mem_wait_q <= 1'b0;

        end

        // New memory request was accepted by the D-cache.
        else if (dmem_active_mem &&
                 !mem_wait_q &&
                 dmem_req_ready_i) begin

            mem_wait_q <= 1'b1;

        end

        // No memory instruction currently in MEM.
        else if (!dmem_active_mem) begin

            mem_wait_q <= 1'b0;

        end

    end

end


// ------------------------------------------------------------------------
// D-cache stall
//
// Do not stall before a request is accepted.
// Once accepted, hold the memory instruction until its response arrives.
// ------------------------------------------------------------------------

assign dcache_stall =
    dmem_active_mem &&
    (
        !mem_wait_q ||
        !dmem_resp_valid_i
    );


// ------------------------------------------------------------------------
// Data memory interface
// ------------------------------------------------------------------------

assign dmem_addr_o =
    alu_result_mem;

assign dmem_wdata_o =
    write_data_mem;


// Issue a request only when there is no outstanding transaction.

assign dmem_read_en_o =
    mem_read_mem &&
    !mem_wait_q;

assign dmem_write_en_o =
    mem_write_mem &&
    !mem_wait_q;




endmodule
