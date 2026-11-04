`timescale 1ns / 1ps

// ============================================================================
// Testbench: cpu_m_tb
// Description: Integrated CPU Pipeline Verification with RV32M Extension &
//              Pipeline Forwarding Verification for Multiplier/Divider results
// ============================================================================

module cpu_m_tb;

    // Clock and Reset
    logic clk;
    logic rst_n;

    // Instruction Memory Interface
    logic [31:0] imem_addr;
    logic [31:0] imem_rdata;

    // Data Memory Interface
    logic [31:0] dmem_addr;
    logic [31:0] dmem_wdata;
    logic        dmem_read_en;
    logic        dmem_write_en;
    logic [31:0] dmem_rdata;

    // CPU Device Under Test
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

    // Mock Instruction Memory (Word-Addressable)
    logic [31:0] instr_mem [0:1023];
    assign imem_rdata = instr_mem[imem_addr[11:2]];

    // Mock Data Memory
    assign dmem_rdata = 32'b0;

    // Clock Generator: 100 MHz (10ns Period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Pipeline Monitoring
    always @(posedge clk) begin
        if (rst_n) begin
            $display("T=%0t | PC=%h | rs1=%0d rs2=%0d rd=%0d | FWD_A=%b FWD_B=%b | M_EN=%b EX_OUT=%0d",
                     $time, dut.pc_ex, dut.rs1_addr_ex, dut.rs2_addr_ex, dut.rd_addr_ex,
                     dut.forward_a, dut.forward_b, dut.m_en_ex, dut.ex_result);
        end
    end

    // Main Test Sequence
    initial begin
        $display("");
        $display("=================================================");
        $display("   RISC-V CPU WITH M-EXTENSION VERIFICATION");
        $display("=================================================");
        $display("");

        // Initialize Instruction Memory with NOPs (ADDI x0, x0, 0)
        for (int i = 0; i < 1024; i++) begin
            instr_mem[i] = 32'h00000013;
        end

        // --------------------------------------------------------
        // Test Assembly Program:
        // --------------------------------------------------------
        // Instr 0: ADDI x1, x0, 20   (x1 = 20)
        instr_mem[0] = 32'h01400093;

        // Instr 1: ADDI x2, x0, 6    (x2 = 6)
        instr_mem[1] = 32'h00600113;

        // Instr 2: MUL  x3, x1, x2   (x3 = 20 * 6 = 120)
        instr_mem[2] = 32'h022081b3;

        // Instr 3: ADD  x4, x3, x1   (x4 = 120 + 20 = 140)  -> RAW Forwarding from MUL!
        instr_mem[3] = 32'h00118233;

        // Instr 4: DIV  x5, x3, x2   (x5 = 120 / 6 = 20)   -> RAW Forwarding into DIV!
        instr_mem[4] = 32'h0221c2b3;

        // Instr 5: REM  x6, x1, x2   (x6 = 20 % 6 = 2)
        instr_mem[5] = 32'h0220e333;

        // Instr 6: MUL  x7, x4, x6   (x7 = 140 * 2 = 280)  -> RAW Forwarding from REM & ADD!
        instr_mem[6] = 32'h026203b3;

        // Reset Sequence
        rst_n = 1'b0;
        #20;
        rst_n = 1'b1;
        $display("CPU Reset Released. Executing RV32IM Program...");

        // Allow enough time for the iterative DIV/REM operations
        // DIV/REM require multiple clock cycles before writeback.
        #1000;

        $display("");
        $display("=================================================");
        $display("            REGISTER WRITEBACK AUDIT");
        $display("=================================================");
        $display("x1 (Expected: 20)  = %0d", dut.u_regfile.rf[1]);
        $display("x2 (Expected: 6)   = %0d", dut.u_regfile.rf[2]);
        $display("x3 (Expected: 120) = %0d [MUL x1, x2]", dut.u_regfile.rf[3]);
        $display("x4 (Expected: 140) = %0d [ADD x3, x1]", dut.u_regfile.rf[4]);
        $display("x5 (Expected: 20)  = %0d [DIV x3, x2]", dut.u_regfile.rf[5]);
        $display("x6 (Expected: 2)   = %0d [REM x1, x2]", dut.u_regfile.rf[6]);
        $display("x7 (Expected: 280) = %0d [MUL x4, x6]", dut.u_regfile.rf[7]);
        $display("=================================================");

        // Self-Checking Assertions
        if ((dut.u_regfile.rf[1] === 32'd20) &&
            (dut.u_regfile.rf[2] === 32'd6)  &&
            (dut.u_regfile.rf[3] === 32'd120) &&
            (dut.u_regfile.rf[4] === 32'd140) &&
            (dut.u_regfile.rf[5] === 32'd20) &&
            (dut.u_regfile.rf[6] === 32'd2)  &&
            (dut.u_regfile.rf[7] === 32'd280)) begin
            $display("\n*************************************************");
            $display("*  RV32IM CPU INTEGRATION TEST PASSED!         *");
            $display("*  MUL, DIV, REM + Pipeline Forwarding SUCCESS! *");
            $display("*************************************************\n");
        end else begin
            $display("\n*************************************************");
            $display("*  RV32IM CPU INTEGRATION TEST FAILED!         *");
            $display("*************************************************\n");
        end

        $finish;
    end

endmodule
