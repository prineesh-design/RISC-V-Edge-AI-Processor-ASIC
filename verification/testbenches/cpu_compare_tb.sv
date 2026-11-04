
`timescale 1ns/1ps

module cpu_compare_tb;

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
    // CLOCK GENERATION
    // ============================================================

    initial begin
        clk = 1'b0;

        forever begin
            #5;
            clk = ~clk;
        end
    end

    // ============================================================
    // INSTRUCTION MEMORY READ
    // ============================================================

    always_comb begin

        if ((imem_addr >> 2) < 1024)
            imem_rdata = instr_mem[imem_addr >> 2];
        else
            imem_rdata = 32'h00000013;

    end

    // ============================================================
    // DATA MEMORY READ
    // ============================================================

    always_comb begin

        if ((dmem_addr >> 2) < 1024)
            dmem_rdata = data_mem[dmem_addr >> 2];
        else
            dmem_rdata = 32'h00000000;

    end

    // ============================================================
    // DATA MEMORY WRITE
    //
    // IMPORTANT:
    // Only this procedural block writes data_mem.
    // This avoids the previous multiple-driver error.
    // ============================================================

    always @(posedge clk) begin

        if (rst_n && dmem_write_en) begin

            if ((dmem_addr >> 2) < 1024) begin

                data_mem[dmem_addr >> 2] = dmem_wdata;

                $display(
                    "STORE : TIME=%0t | ADDR=%08h | DATA=%08h",
                    $time,
                    dmem_addr,
                    dmem_wdata
                );

            end

        end

    end

    // ============================================================
    // TEST INITIALIZATION
    // ============================================================

    initial begin

        // --------------------------------------------------------
        // Initialize instruction memory
        // --------------------------------------------------------

        for (i = 0; i < 1024; i = i + 1)
            instr_mem[i] = 32'h00000013;

        // --------------------------------------------------------
        // Initialize data memory
        //
        // This is done before simulation starts.
        // No always_ff is used for data_mem.
        // --------------------------------------------------------

        for (i = 0; i < 1024; i = i + 1)
            data_mem[i] = 32'h00000000;

        // --------------------------------------------------------
        // NOP PROGRAM
        // --------------------------------------------------------

        instr_mem[0] = 32'h00000013;
        instr_mem[1] = 32'h00000013;
        instr_mem[2] = 32'h00000013;
        instr_mem[3] = 32'h00000013;
        instr_mem[4] = 32'h00000013;

        // --------------------------------------------------------
        // RESET
        // --------------------------------------------------------

        rst_n = 1'b0;

        #20;

        rst_n = 1'b1;

        // --------------------------------------------------------
        // START MESSAGE
        // --------------------------------------------------------

        $display("");
        $display("==================================================");
        $display("       RISC-V CPU SIMULATION STARTED");
        $display("==================================================");
        $display("");

        // --------------------------------------------------------
        // RUN
        // --------------------------------------------------------

        #500;

        // --------------------------------------------------------
        // COMPLETION MESSAGE
        // --------------------------------------------------------

        $display("");
        $display("==================================================");
        $display("       RISC-V CPU SIMULATION COMPLETED");
        $display("==================================================");
        $display("");

        $finish;

    end

    // ============================================================
    // CPU ACTIVITY MONITOR
    // ============================================================

    always @(posedge clk) begin

        if (rst_n) begin

            $display(
                "TIME=%0t | PC=%08h | INSTR=%08h | DADDR=%08h | READ=%b | WRITE=%b | WDATA=%08h | RDATA=%08h",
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


