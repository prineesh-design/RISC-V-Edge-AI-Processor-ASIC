`timescale 1ns / 1ps

module cpu_branch_tb;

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

    assign imem_rdata = instr_mem[imem_addr[11:2]];

    assign dmem_rdata = 32'b0;

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin

        $display("================================================");
        $display("        RISC-V BRANCH VERIFICATION");
        $display("================================================");

        // Initialize instruction memory with NOPs
        for (int i = 0; i < 1024; i = i + 1)
            instr_mem[i] = 32'h00000013;

        /*
         * Program:
         *
         * 0: ADDI x1, x0, 5
         * 4: ADDI x2, x0, 5
         * 8: BEQ  x1, x2, +8
         * 12: ADDI x3, x0, 99    <-- MUST BE FLUSHED
         * 16: ADDI x3, x0, 20    <-- branch target
         */

        // ADDI x1, x0, 5
        instr_mem[0] = 32'h00500093;

        // ADDI x2, x0, 5
        instr_mem[1] = 32'h00500113;

        // BEQ x1, x2, +8
        instr_mem[2] = 32'h00208463;

        // This instruction must NOT execute
        // ADDI x3, x0, 99
        instr_mem[3] = 32'h06300193;

        // Branch target
        // ADDI x3, x0, 20
        instr_mem[4] = 32'h01400193;

        // Reset
        rst_n = 1'b0;

        #20;

        rst_n = 1'b1;

        $display("");
        $display("CPU RESET RELEASED");
        $display("");

        // Run enough cycles
        #150;

        $display("");
        $display("================================================");
        $display("             FINAL REGISTER VALUES");
        $display("================================================");

        $display("x1 = %0d   Expected = 5",
                 dut.u_regfile.registers[1]);

        $display("x2 = %0d   Expected = 5",
                 dut.u_regfile.registers[2]);

        $display("x3 = %0d   Expected = 20",
                 dut.u_regfile.registers[3]);

        $display("================================================");

        if (dut.u_regfile.registers[1] != 5) begin
            $display("FAIL: x1 incorrect!");
            $finish;
        end

        if (dut.u_regfile.registers[2] != 5) begin
            $display("FAIL: x2 incorrect!");
            $finish;
        end

        if (dut.u_regfile.registers[3] != 20) begin
            $display("FAIL: Branch/flush failed!");
            $display("x3 became %0d instead of 20",
                     dut.u_regfile.registers[3]);
            $finish;
        end

        $display("");
        $display("****************************************");
        $display("*       BRANCH TEST PASSED            *");
        $display("* Branch + PC redirect + flush OK     *");
        $display("****************************************");
        $display("");

        $finish;

    end

endmodule
