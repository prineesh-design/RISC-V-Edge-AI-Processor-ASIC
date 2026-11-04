`timescale 1ns / 1ps
`include "riscv_defines.svh"

module alu_tb;
    logic [31:0] operand_a;
    logic [31:0] operand_b;
    logic [3:0]  alu_op;
    logic [31:0] alu_result;
    logic        zero;

    alu dut (
        .operand_a_i (operand_a),
        .operand_b_i (operand_b),
        .alu_op_i    (alu_op),
        .alu_result_o(alu_result),
        .zero_o      (zero)
    );

    initial begin
        $display("Starting ALU Unit Test...");
        
        // Test 1: ADD
        operand_a = 32'd10; operand_b = 32'd20; alu_op = `ALU_ADD; #10;
        if (alu_result !== 32'd30) $display("FAIL: ADD 10+20 = %0d", alu_result);
        
        // Test 2: SUB
        operand_a = 32'd50; operand_b = 32'd20; alu_op = `ALU_SUB; #10;
        if (alu_result !== 32'd30) $display("FAIL: SUB 50-20 = %0d", alu_result);

        // Test 3: ZERO FLAG
        operand_a = 32'd15; operand_b = 32'd15; alu_op = `ALU_SUB; #10;
        if (zero !== 1'b1) $display("FAIL: ZERO flag not set on 15-15");

        // Test 4: SLT (Set Less Than - Signed)
        operand_a = -32'd5; operand_b = 32'd10; alu_op = `ALU_SLT; #10;
        if (alu_result !== 32'd1) $display("FAIL: SLT -5 < 10");

        $display("ALU Unit Test Finished.");
        $finish;
    end
endmodule
