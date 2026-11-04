`timescale 1ns / 1ps
`include "riscv_defines.svh"

module decoder_tb;
    logic [31:0] instr;
    logic [6:0]  opcode;
    logic [4:0]  rd_addr, rs1_addr, rs2_addr;
    logic [2:0]  funct3;
    logic [6:0]  funct7;
    logic [31:0] imm;
    logic        reg_write, alu_src, branch_en, mem_read, mem_write, wb_sel;
    logic [3:0]  alu_op;

    decoder dut (
        .instr_i(instr),
        .opcode_o(opcode), .rd_addr_o(rd_addr), .funct3_o(funct3), 
        .rs1_addr_o(rs1_addr), .rs2_addr_o(rs2_addr), .funct7_o(funct7), .imm_o(imm),
        .reg_write_o(reg_write), .alu_op_o(alu_op), .alu_src_o(alu_src),
        .branch_en_o(branch_en), .mem_read_o(mem_read), .mem_write_o(mem_write), .wb_sel_o(wb_sel)
    );

    initial begin
        $display("Starting Decoder Unit Test...");
        
        // Test 1: ADDI x1, x0, 5 (00500093)
        instr = 32'h00500093; #10;
        if (opcode !== `OPCODE_OP_IMM || reg_write !== 1'b1 || alu_src !== 1'b1 || imm !== 32'd5)
            $display("FAIL: ADDI decode incorrect.");

        // Test 2: ADD x3, x1, x2 (002081b3)
        instr = 32'h002081b3; #10;
        if (opcode !== `OPCODE_OP || reg_write !== 1'b1 || alu_src !== 1'b0)
            $display("FAIL: ADD decode incorrect.");

        // Test 3: BEQ x1, x2, offset (OPCODE_BRANCH)
        instr = 32'h00208063; // beq x1, x2, 0
        #10;
        if (opcode !== `OPCODE_BRANCH || branch_en !== 1'b1 || reg_write !== 1'b0)
            $display("FAIL: BEQ decode incorrect.");

        $display("Decoder Unit Test Finished.");
        $finish;
    end
endmodule
