`timescale 1ns / 1ps
`include "riscv_defines.svh"

module m_extension_tb;

    logic clk;
    logic rst_n;

    logic [31:0] operand_a;
    logic [31:0] operand_b;
    logic [2:0]  m_op;
    logic        m_en;

    logic        start;
    logic        busy;
    logic        done;

    logic [31:0] result;

    integer pass_count;
    integer fail_count;

    m_extension dut (
        .clk         (clk),
        .rst_n       (rst_n),

        .operand_a_i (operand_a),
        .operand_b_i (operand_b),
        .m_op_i      (m_op),
        .m_en_i      (m_en),

        .start_i     (start),
        .busy_o      (busy),
        .done_o      (done),

        .m_result_o  (result)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin

        pass_count = 0;
        fail_count = 0;

        operand_a = 32'b0;
        operand_b = 32'b0;
        m_op      = 3'b000;
        m_en      = 1'b0;
        start     = 1'b0;
        rst_n     = 1'b0;

        #20;
        rst_n = 1'b1;

        #10;

        // ========================================================
        // MUL
        // ========================================================

        check_comb("MUL 20 * 5",
                   32'd20, 32'd5,
                   `M_OP_MUL, 32'd100);

        check_comb("MUL -25 * 4",
                   32'hFFFF_FFE7, 32'd4,
                   `M_OP_MUL, 32'hFFFF_FF9C);

        check_comb("MUL -10 * -10",
                   32'hFFFF_FFF6, 32'hFFFF_FFF6,
                   `M_OP_MUL, 32'd100);


        // ========================================================
        // MULH
        // ========================================================

        check_comb("MULH max * max",
                   32'h7FFF_FFFF, 32'h7FFF_FFFF,
                   `M_OP_MULH, 32'h3FFF_FFFF);

        check_comb("MULH INT_MIN * 2",
                   32'h8000_0000, 32'd2,
                   `M_OP_MULH, 32'hFFFF_FFFF);


        // ========================================================
        // MULHSU
        // ========================================================

        check_comb("MULHSU -5 * 0x80000000",
                   32'hFFFF_FFFB, 32'h8000_0000,
                   `M_OP_MULHSU, 32'hFFFF_FFFD);


        // ========================================================
        // MULHU
        // ========================================================

        check_comb("MULHU max * max",
                   32'hFFFF_FFFF, 32'hFFFF_FFFF,
                   `M_OP_MULHU, 32'hFFFF_FFFE);


        // ========================================================
        // DIV
        // ========================================================

        check_div("DIV 100 / 10",
                  32'd100, 32'd10,
                  `M_OP_DIV, 32'd10);

        check_div("DIV -100 / 10",
                  32'hFFFF_FF9C, 32'd10,
                  `M_OP_DIV, 32'hFFFF_FFF6);

        check_div("DIV -100 / -10",
                  32'hFFFF_FF9C, 32'hFFFF_FFF6,
                  `M_OP_DIV, 32'd10);

        check_div("DIV by zero",
                  32'd50, 32'd0,
                  `M_OP_DIV, 32'hFFFF_FFFF);

        check_div("DIV signed overflow",
                  32'h8000_0000, 32'hFFFF_FFFF,
                  `M_OP_DIV, 32'h8000_0000);


        // ========================================================
        // DIVU
        // ========================================================

        check_div("DIVU 1000 / 25",
                  32'd1000, 32'd25,
                  `M_OP_DIVU, 32'd40);

        check_div("DIVU by zero",
                  32'd100, 32'd0,
                  `M_OP_DIVU, 32'hFFFF_FFFF);


        // ========================================================
        // REM
        // ========================================================

        check_div("REM 14 % 3",
                  32'd14, 32'd3,
                  `M_OP_REM, 32'd2);

        check_div("REM -14 % 3",
                  32'hFFFF_FFF2, 32'd3,
                  `M_OP_REM, 32'hFFFF_FFFE);

        check_div("REM 14 % -3",
                  32'd14, 32'hFFFF_FFFD,
                  `M_OP_REM, 32'd2);

        check_div("REM by zero",
                  32'd42, 32'd0,
                  `M_OP_REM, 32'd42);

        check_div("REM signed overflow",
                  32'h8000_0000, 32'hFFFF_FFFF,
                  `M_OP_REM, 32'd0);


        // ========================================================
        // REMU
        // ========================================================

        check_div("REMU 105 % 10",
                  32'd105, 32'd10,
                  `M_OP_REMU, 32'd5);

        check_div("REMU by zero",
                  32'd99, 32'd0,
                  `M_OP_REMU, 32'd99);


        // ========================================================
        // FINAL
        // ========================================================

        $display("");
        $display("==========================================");
        $display("RV32M ITERATIVE DIVIDER TEST COMPLETE");
        $display("==========================================");
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);
        $display("==========================================");

        if (fail_count == 0) begin
            $display("RESULT: ALL TESTS PASSED");
            $finish(0);
        end
        else begin
            $display("RESULT: TEST FAILURE");
            $finish(1);
        end
    end


    task automatic check_comb(
        input string test_name,
        input logic [31:0] a,
        input logic [31:0] b,
        input logic [2:0]  op,
        input logic [31:0] expected
    );
        begin
            operand_a = a;
            operand_b = b;
            m_op      = op;
            m_en      = 1'b1;
            start     = 1'b0;

            #2;

            if (result === expected) begin
                $display("[PASS] %-40s Got = 0x%08h",
                         test_name, result);
                pass_count = pass_count + 1;
            end
            else begin
                $display("[FAIL] %-40s Got = 0x%08h Expected = 0x%08h",
                         test_name, result, expected);
                fail_count = fail_count + 1;
            end

            m_en = 1'b0;
            #2;
        end
    endtask


    task automatic check_div(
        input string test_name,
        input logic [31:0] a,
        input logic [31:0] b,
        input logic [2:0]  op,
        input logic [31:0] expected
    );

        integer cycles;

        begin
            operand_a = a;
            operand_b = b;
            m_op      = op;
            m_en      = 1'b1;
            start     = 1'b0;

            @(negedge clk);

            start = 1'b1;

            @(negedge clk);

            start = 1'b0;

            cycles = 0;

            while (!done && cycles < 40) begin
                @(negedge clk);
                cycles = cycles + 1;
            end

            if (!done && cycles >= 40) begin
                $display("[FAIL] %-40s TIMEOUT",
                         test_name);
                fail_count = fail_count + 1;
            end
            else if (result === expected) begin
                $display("[PASS] %-40s Got = 0x%08h Cycles = %0d",
                         test_name, result, cycles);
                pass_count = pass_count + 1;
            end
            else begin
                $display("[FAIL] %-40s Got = 0x%08h Expected = 0x%08h",
                         test_name, result, expected);
                fail_count = fail_count + 1;
            end

            m_en = 1'b0;

            @(negedge clk);
        end
    endtask

endmodule
