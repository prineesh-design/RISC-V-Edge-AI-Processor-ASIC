
`timescale 1ns / 1ps

module cpu_hazard_tb;

    logic clk;
    logic rst_n;

    // Instruction memory interface
    logic [31:0] imem_addr;
    logic [31:0] imem_rdata;

    // Data memory interface
    logic [31:0] dmem_addr;
    logic [31:0] dmem_wdata;
    logic        dmem_read_en;
    logic        dmem_write_en;
    logic [31:0] dmem_rdata;

    // Instruction memory
    logic [31:0] instr_mem [0:1023];

    // Data memory
    logic [31:0] data_mem [0:1023];

    integer i;

    // ============================================================
    // DUT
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
    // CLOCK
    // ============================================================

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // ============================================================
    // INSTRUCTION MEMORY
    // ============================================================

    assign imem_rdata = instr_mem[imem_addr[11:2]];

    // ============================================================
    // DATA MEMORY READ
    // ============================================================

    assign dmem_rdata = dmem_read_en ?
                        data_mem[dmem_addr[11:2]] :
                        32'b0;

    // ============================================================
    // DATA MEMORY WRITE
    // ============================================================

    always @(posedge clk) begin
        if (dmem_write_en) begin
            data_mem[dmem_addr[11:2]] <= dmem_wdata;

            $display("T=%0t | STORE | Address=%0d | Data=%0d",
                     $time,
                     dmem_addr,
                     dmem_wdata);
        end
    end

    // ============================================================
    // TEST PROGRAM
    // ============================================================

    initial begin

        $display("================================================");
        $display("       RISC-V LOAD-USE HAZARD VERIFICATION");
        $display("================================================");

        // Initialize instruction memory
        for (i = 0; i < 1024; i = i + 1) begin
            instr_mem[i] = 32'h00000013;   // NOP
        end

        // Initialize data memory
        for (i = 0; i < 1024; i = i + 1) begin
            data_mem[i] = 32'b0;
        end

        // ========================================================
        // Program
        // ========================================================

        // Address 0:
        // ADDI x1, x0, 100
        instr_mem[0] = 32'h06400093;

        // Address 4:
        // LW x2, 0(x1)
        // x2 = MEM[x1]
        instr_mem[1] = 32'h0000A103;

        // Address 8:
        // ADD x3, x2, x2
        //
        // IMPORTANT:
        // This instruction immediately uses x2 produced by LW.
        // Therefore a load-use hazard must occur.
        instr_mem[2] = 32'h002101B3;

        // Address 12:
        // ADDI x4, x3, 1
        instr_mem[3] = 32'h00118213;

        // Address 16:
        // NOP
        instr_mem[4] = 32'h00000013;

        // Address 20:
        // NOP
        instr_mem[5] = 32'h00000013;

        // ========================================================
        // Put test value into memory
        //
        // x1 will calculate address 100.
        // data_mem[25] corresponds to byte address 100.
        // ========================================================

        data_mem[25] = 32'd20;

        // ========================================================
        // RESET
        // ========================================================

        rst_n = 1'b0;

        #20;

        rst_n = 1'b1;

        $display("");
        $display("CPU RESET RELEASED");
        $display("");

        // ========================================================
        // RUN
        // ========================================================

        #150;

        // ========================================================
        // FINAL RESULTS
        // ========================================================

        $display("");
        $display("================================================");
        $display("             FINAL REGISTER VALUES");
        $display("================================================");

        $display("x1 = %0d   Expected = 100",
                 dut.u_regfile.registers[1]);

        $display("x2 = %0d   Expected = 20",
                 dut.u_regfile.registers[2]);

        $display("x3 = %0d   Expected = 40",
                 dut.u_regfile.registers[3]);

        $display("x4 = %0d   Expected = 41",
                 dut.u_regfile.registers[4]);

        $display("================================================");

        // ========================================================
        // CHECK RESULTS
        // ========================================================

        if ((dut.u_regfile.registers[1] == 100) &&
            (dut.u_regfile.registers[2] == 20)  &&
            (dut.u_regfile.registers[3] == 40)  &&
            (dut.u_regfile.registers[4] == 41)) begin

            $display("");
            $display("****************************************");
            $display("*       HAZARD TEST PASSED            *");
            $display("* Load-use stall + forwarding OK       *");
            $display("****************************************");

        end
        else begin

            $display("");
            $display("****************************************");
            $display("*       HAZARD TEST FAILED            *");
            $display("* Check hazard/stall logic             *");
            $display("****************************************");

        end

        $finish;

    end

endmodule

