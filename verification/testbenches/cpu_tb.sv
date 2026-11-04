`timescale 1ns / 1ps

module cpu_tb;

    // ============================================================
    // 1. CLOCK AND RESET
    // ============================================================
    logic clk;
    logic rst_n;

    // ============================================================
    // 2. INSTRUCTION MEMORY INTERFACE
    // ============================================================
    logic [31:0] imem_addr;
    logic [31:0] imem_rdata;

    // ============================================================
    // 3. DATA MEMORY INTERFACE
    // ============================================================
    logic [31:0] dmem_addr;
    logic [31:0] dmem_wdata;
    logic        dmem_read_en;
    logic        dmem_write_en;
    logic [31:0] dmem_rdata;

    // ============================================================
    // 4. CPU DUT
    // ============================================================
    riscv_core dut (
        .clk             (clk),
        .rst_n           (rst_n),

        .imem_addr_o     (imem_addr),
        .imem_rdata_i    (imem_rdata),

        .dmem_addr_o     (dmem_addr),
        .dmem_wdata_o    (dmem_wdata),
        .dmem_read_en_o  (dmem_read_en),
        .dmem_write_en_o (dmem_write_en),
        .dmem_rdata_i    (dmem_rdata)
    );

    // ============================================================
    // 5. MOCK INSTRUCTION MEMORY
    // ============================================================
    logic [31:0] instr_mem [0:1023];

    assign imem_rdata = instr_mem[imem_addr[11:2]];

    // ============================================================
    // 6. MOCK DATA MEMORY
    // ============================================================
    // No load/store instructions in this test yet.
    // Therefore return zero for data memory reads.
    assign dmem_rdata = 32'b0;

    // ============================================================
    // 7. CLOCK GENERATION
    // 100 MHz clock: 10 ns period
    // ============================================================
    initial begin
        clk = 1'b0;

        forever begin
            #5 clk = ~clk;
        end
    end

    // ============================================================
    // 8. PIPELINE DEBUG
    // ============================================================
    always @(posedge clk) begin

        if (rst_n) begin

            $display(
                "T=%0t | PC=%h | rs1=%0d rs2=%0d rd=%0d | FWD_A=%b FWD_B=%b | ALU_A=%0d ALU_B=%0d ALU_OUT=%0d",
                $time,
                dut.pc_ex,
                dut.rs1_addr_ex,
                dut.rs2_addr_ex,
                dut.rd_addr_ex,
                dut.forward_a,
                dut.forward_b,
                dut.alu_operand_a,
                dut.alu_operand_b,
                dut.alu_result_ex
            );

        end
    end

    // ============================================================
    // 9. MAIN TEST
    // ============================================================
    initial begin

        $display("");
        $display("================================================");
        $display("      RISC-V CPU PIPELINE VERIFICATION");
        $display("================================================");
        $display("");

        // --------------------------------------------------------
        // Initialize instruction memory with NOP
        // NOP = ADDI x0, x0, 0
        // --------------------------------------------------------
        for (int i = 0; i < 1024; i = i + 1) begin
            instr_mem[i] = 32'h00000013;
        end

        // --------------------------------------------------------
        // Test Program
        // --------------------------------------------------------

        // Instruction 0
        // ADDI x1, x0, 5
        // x1 = 5
        instr_mem[0] = 32'h00500093;

        // Instruction 1
        // ADDI x2, x0, 10
        // x2 = 10
        instr_mem[1] = 32'h00a00113;

        // Instruction 2
        // ADD x3, x1, x2
        // x3 = x1 + x2
        // x3 = 5 + 10 = 15
        instr_mem[2] = 32'h002081b3;

        // Instruction 3
        // SUB x4, x3, x1
        // x4 = x3 - x1
        // x4 = 15 - 5 = 10
        instr_mem[3] = 32'h40118233;

        // --------------------------------------------------------
        // Reset CPU
        // --------------------------------------------------------
        rst_n = 1'b0;

        #20;

        rst_n = 1'b1;

        $display("");
        $display("CPU RESET RELEASED");
        $display("");

        // --------------------------------------------------------
        // Run enough cycles for pipeline to fill and drain
        // --------------------------------------------------------
        #120;

        // ========================================================
        // FINAL REGISTER VALUES
        // ========================================================

        $display("");
        $display("================================================");
        $display("             FINAL REGISTER VALUES");
        $display("================================================");

        $display(
            "x1 = %0d   Expected = 5",
            dut.u_regfile.rf[1]
        );

        $display(
            "x2 = %0d   Expected = 10",
            dut.u_regfile.rf[2]
        );

        $display(
            "x3 = %0d   Expected = 15",
            dut.u_regfile.rf[3]
        );

        $display(
            "x4 = %0d   Expected = 10",
            dut.u_regfile.rf[4]
        );

        $display("================================================");

        // ========================================================
        // CHECK RESULTS
        // ========================================================

        if (dut.u_regfile.rf[1] !== 32'd5) begin
            $display("FAIL: x1 incorrect!");
        end

        if (dut.u_regfile.rf[2] !== 32'd10) begin
            $display("FAIL: x2 incorrect!");
        end

        if (dut.u_regfile.rf[3] !== 32'd15) begin
            $display("FAIL: x3 incorrect!");
        end

        if (dut.u_regfile.rf[4] !== 32'd10) begin
            $display("FAIL: x4 incorrect!");
        end

        // ========================================================
        // OVERALL RESULT
        // ========================================================

        if ((dut.u_regfile.rf[1] === 32'd5) &&
            (dut.u_regfile.rf[2] === 32'd10) &&
            (dut.u_regfile.rf[3] === 32'd15) &&
            (dut.u_regfile.rf[4] === 32'd10)) begin

            $display("");
            $display("****************************************");
            $display("*        CPU TEST PASSED              *");
            $display("* Pipeline + ALU + RegFile +          *");
            $display("* Decoder + Forwarding working         *");
            $display("****************************************");
            $display("");

        end
        else begin

            $display("");
            $display("****************************************");
            $display("*        CPU TEST FAILED              *");
            $display("* Check pipeline/forwarding logic      *");
            $display("****************************************");
            $display("");

        end

        $finish;

    end

endmodule