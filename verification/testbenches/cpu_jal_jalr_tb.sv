
`timescale 1ns / 1ps

module cpu_jal_jalr_tb;

    logic clk;
    logic rst_n;

    logic [31:0] imem_addr;
    logic [31:0] imem_rdata;

    logic [31:0] dmem_addr;
    logic [31:0] dmem_wdata;
    logic        dmem_read_en;
    logic        dmem_write_en;
    logic [31:0] dmem_rdata;

    logic [31:0] instr_mem [0:1023];

    // ============================================================
    // CPU
    // ============================================================

    riscv_core dut (
        .clk            (clk),
        .rst_n          (rst_n),

        .imem_addr_o    (imem_addr),
        .imem_rdata_i   (imem_rdata),

        .dmem_addr_o    (dmem_addr),
        .dmem_wdata_o   (dmem_wdata),
        .dmem_read_en_o (dmem_read_en),
        .dmem_write_en_o(dmem_write_en),
        .dmem_rdata_i   (dmem_rdata)
    );

    // Instruction memory
    assign imem_rdata = instr_mem[imem_addr[11:2]];

    // No data-memory operation required for this test
    assign dmem_rdata = 32'b0;

    // ============================================================
    // CLOCK
    // ============================================================

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // ============================================================
    // TEST PROGRAM
    // ============================================================

    initial begin

        $display("================================================");
        $display("        RISC-V JAL/JALR VERIFICATION");
        $display("================================================");
        $display("");

        // Initialize memory with NOP
        for (int i = 0; i < 1024; i = i + 1)
            instr_mem[i] = 32'h00000013;

        /*
         * Program:
         *
         * Address 0:
         *   ADDI x1, x0, 10
         *
         * Address 4:
         *   JAL x5, +12
         *
         * Address 8:
         *   ADDI x2, x0, 99
         *   This instruction should be skipped.
         *
         * Address 12:
         *   ADDI x3, x0, 20
         *   This instruction should also be skipped depending
         *   on jump target.
         *
         * Address 16:
         *   ADDI x4, x0, 30
         *
         *
         * The main purpose is to check:
         *
         * 1. JAL changes PC.
         * 2. Wrong-path instructions are flushed.
         * 3. JAL writes return address to rd.
         */

        // ADDI x1, x0, 10
        instr_mem[0] = 32'h00A00093;

        // JAL x5, +16
        // PC = 4
        // Target = 4 + 16 = 20
        instr_mem[1] = 32'h010002EF;

        // This must NOT execute
        // ADDI x2, x0, 99
        instr_mem[2] = 32'h06300113;

        // This must NOT execute
        // ADDI x3, x0, 20
        instr_mem[3] = 32'h01400193;

        // This must NOT execute
        // ADDI x4, x0, 30
        instr_mem[4] = 32'h01E00213;

        // Jump target: address 20
        // ADDI x6, x0, 60
        instr_mem[5] = 32'h03C00313;

        // NOP
        instr_mem[6] = 32'h00000013;

        // ========================================================
        // RESET
        // ========================================================

        rst_n = 1'b0;

        #20;

        rst_n = 1'b1;

        $display("CPU RESET RELEASED");
        $display("");

        // Allow pipeline to execute
        #150;

        // ========================================================
        // RESULTS
        // ========================================================

        $display("");
        $display("================================================");
        $display("             FINAL REGISTER VALUES");
        $display("================================================");

        $display("x1 = %0d   Expected = 10",
                 dut.u_regfile.registers[1]);

        $display("x2 = %0d   Expected = 0",
                 dut.u_regfile.registers[2]);

        $display("x3 = %0d   Expected = 0",
                 dut.u_regfile.registers[3]);

        $display("x4 = %0d   Expected = 0",
                 dut.u_regfile.registers[4]);

        $display("x5 = %0d   Expected = 8",
                 dut.u_regfile.registers[5]);

        $display("x6 = %0d   Expected = 60",
                 dut.u_regfile.registers[6]);

        $display("================================================");

        // ========================================================
        // CHECK
        // ========================================================

        if ((dut.u_regfile.registers[1] == 10) &&
            (dut.u_regfile.registers[2] == 0)  &&
            (dut.u_regfile.registers[3] == 0)  &&
            (dut.u_regfile.registers[4] == 0)  &&
            (dut.u_regfile.registers[5] == 8)  &&
            (dut.u_regfile.registers[6] == 60)) begin

            $display("");
            $display("****************************************");
            $display("*       JAL TEST PASSED               *");
            $display("* Jump + link register + flush OK     *");
            $display("****************************************");

        end
        else begin

            $display("");
            $display("****************************************");
            $display("*       JAL TEST FAILED               *");
            $display("* Check JAL decode/PC/flush logic      *");
            $display("****************************************");

        end

        $finish;

    end

endmodule


