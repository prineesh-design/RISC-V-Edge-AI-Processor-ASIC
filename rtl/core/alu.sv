`timescale 1ns / 1ps
`include "riscv_defines.svh"

module alu (
    input  logic [31:0] operand_a_i,
    input  logic [31:0] operand_b_i,
    input  logic [3:0]  alu_op_i,

    output logic [31:0] alu_result_o,
    output logic        zero_o
);

    always_comb begin
        case (alu_op_i)
            `ALU_ADD:  alu_result_o = operand_a_i + operand_b_i;
            `ALU_SUB:  alu_result_o = operand_a_i - operand_b_i;
            `ALU_SLL:  alu_result_o = operand_a_i << operand_b_i[4:0];
            `ALU_SLT:  alu_result_o = {31'b0, ($signed(operand_a_i) < $signed(operand_b_i))};
            `ALU_SLTU: alu_result_o = {31'b0, (operand_a_i < operand_b_i)};
            `ALU_XOR:  alu_result_o = operand_a_i ^ operand_b_i;
            `ALU_SRL:  alu_result_o = operand_a_i >> operand_b_i[4:0];
            `ALU_SRA:  alu_result_o = $signed(operand_a_i) >>> operand_b_i[4:0];
            `ALU_OR:   alu_result_o = operand_a_i | operand_b_i;
            `ALU_AND:  alu_result_o = operand_a_i & operand_b_i;
            default:   alu_result_o = 32'b0;
        endcase
    end

    // Zero flag used for branch conditions
    assign zero_o = (alu_result_o == 32'b0);

endmodule
