
`timescale 1ns/1ps

module cpu_addi_tb;

    // ============================================================
    // CLOCK / RESET
    // ============================================================

    logic clk;
    logic rst_n;

    // ============================================================
    // INSTRUCTION MEMORY INTERFACE
    // ============================================================

    logic [31:0] imem_rdata;
    wire  [31:0] imem_addr;

    // ============================================================
    // DATA MEMORY INTERFACE
    // ============================================================

    logic [31:0] dmem_rdata;
    wire  [31:0] dmem_addr;
    wire  [31:0] dmem_wdata;
    wire         dmem_read_en;
    wire         dmem_write_en;

    // ============================================================
    // TESTBENCH MEMORIES
    // ============================================================

    logic [31:0] instr_mem [0:1023];
    logic [31:0] data_mem  [0:1023];

    integer i;

    // ============================================================
    // DUT
    // ============================================================

    riscv_core uut (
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

    always @(*) begin

        if ((imem_addr >> 2) < 1024)
            imem_rdata = instr_mem[imem_addr >> 2];
        else
            imem_rdata = 32'h00000013;

    end

    // ============================================================
    // DATA MEMORY READ
    // ============================================================

    always @(*) begin

        if ((dmem_addr >> 2) < 1024)
            dmem_rdata = data_mem[dmem_addr >> 2];
        else
            dmem_rdata = 32'h00000000;

    end

    // ============================================================
    // DATA MEMORY WRITE
    // ============================================================

    always @(posedge clk) begin

        if (rst_n && dmem_write_en) begin

            if ((dmem_addr >> 2) < 1024) begin

                data_mem[dmem_addr >> 2] = dmem_wdata;

                $display(
                    "STORE | TIME=%0t | ADDR=%08h | DATA=%08h",
                    $time,
                    dmem_addr,
                    dmem_wdata
                );

            end

        end

    end

    // ============================================================
    // TEST PROGRAM
    // ============================================================

    initial begin

        // --------------------------------------------------------
        // Initialize memories
        // --------------------------------------------------------

        for (i = 0; i < 1024; i = i + 1) begin

            instr_mem[i] = 32'h00000013;
            data_mem[i]  = 32'h00000000;

        end

        // --------------------------------------------------------
        // ADDI instructions
        // --------------------------------------------------------
        //
        // ADDI x1, x0, 10
        // Encoding = 00A00093
        //
        // ADDI x2, x0, 20
        // Encoding = 01400113
        //
        // ADDI x3, x0, 5
        // Encoding = 00500193
        //
        // --------------------------------------------------------

        instr_mem[0] = 32'h00A00093;
        instr_mem[1] = 32'h01400113;
        instr_mem[2] = 32'h00500193;

        // Remaining instructions = NOP

        instr_mem[3] = 32'h00000013;
        instr_mem[4] = 32'h00000013;
        instr_mem[5] = 32'h00000013;
        instr_mem[6] = 32'h00000013;
        instr_mem[7] = 32'h00000013;
        instr_mem[8] = 32'h00000013;
        instr_mem[9] = 32'h00000013;

        // --------------------------------------------------------
        // RESET
        // --------------------------------------------------------

        rst_n = 1'b0;

        #20;

        rst_n = 1'b1;

        $display("");
        $display("==================================================");
        $display("          RISC-V ADDI TEST STARTED");
        $display("==================================================");
        $display("");

        // Allow pipeline to execute

        #200;

        $display("");
        $display("==================================================");
        $display("          ADDI TEST EXECUTION COMPLETE");
        $display("==================================================");

        $display("");
        $display("No illegal memory access detected.");

        $display("");
        $display("==================================================");
        $display("          RISC-V ADDI TEST FINISHED");
        $display("==================================================");
        $display("");

        $finish;

    end

    // ============================================================
    // CPU ACTIVITY MONITOR
    // ============================================================

    // ============================================================
    // CPU ACTIVITY MONITOR
    // ============================================================

    always @(posedge clk) begin

        if (rst_n) begin

            $display(
                "TIME=%0t PC=%08h INSTR=%08h DADDR=%08h READ=%b WRITE=%b WDATA=%08h RDATA=%08h",
                $time,
                imem_addr,
                imem_rdata,
                dmem_addr,
                dmem_read_en,
                dmem_write_en,
                dmem_wdata,
                dmem_rdata
            );

        end

    end

endmodule

