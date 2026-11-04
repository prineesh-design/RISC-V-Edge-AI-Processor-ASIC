// ============================================================================
// File: C:/user_project/rtl/memory/riscv_core_dcache_top.sv
// Description: Top-Level Module Integrating 5-Stage RV32 CPU, L1 Data Cache,
//              and Main Memory Subsystem.
// ============================================================================

`timescale 1ns / 1ps

module riscv_core_dcache_top (
    input  logic        clk,
    input  logic        rst_n,

    // Instruction Memory Interface (Driven by Testbench / Instruction ROM)
    output logic [31:0] imem_addr_o,
    input  logic [31:0] imem_rdata_i
);

    // ------------------------------------------------------------------------
    // CPU to L1 Data Cache Interconnect Signals
    // ------------------------------------------------------------------------
    logic [31:0] dmem_addr;
    logic [31:0] dmem_wdata;
    logic        dmem_read_en;
    logic        dmem_write_en;
    logic [31:0] dmem_rdata;
    logic        dmem_req_ready;
    logic        dmem_resp_valid;

    logic        cpu_req_valid;

    // Combine read & write enables into a unified CPU request valid
    assign cpu_req_valid = dmem_read_en | dmem_write_en;

    // ------------------------------------------------------------------------
    // L1 Data Cache to Main Memory Interconnect Signals
    // ------------------------------------------------------------------------
    logic        mem_req_valid;
    logic        mem_req_ready;
    logic        mem_write;
    logic [31:0] mem_addr;
    logic [31:0] mem_wdata;
    logic [3:0]  mem_byte_en;
    logic        mem_resp_valid;
    logic [31:0] mem_rdata;

    // ========================================================================
    // 1. 5-STAGE PIPELINED RISC-V CORE INSTANCE
    // ========================================================================
    riscv_core u_riscv_core (
        .clk               (clk),
        .rst_n             (rst_n),

        // Instruction Memory Interface
        .imem_addr_o       (imem_addr_o),
        .imem_rdata_i       (imem_rdata_i),

        // Data Memory Interface
        .dmem_addr_o       (dmem_addr),
        .dmem_wdata_o      (dmem_wdata),
        .dmem_read_en_o    (dmem_read_en),
        .dmem_write_en_o   (dmem_write_en),
        .dmem_rdata_i      (dmem_rdata),
        .dmem_req_ready_i  (dmem_req_ready),
        .dmem_resp_valid_i (dmem_resp_valid)
    );

    // ========================================================================
    // 2. L1 DATA CACHE INSTANCE (16 Lines, 32-bit Word, Write-Through)
    // ========================================================================
    l1_dcache #(
        .CACHE_LINES(16),
        .ADDR_WIDTH(32),
        .DATA_WIDTH(32)
    ) u_l1_dcache (
        .clk            (clk),
        .rst_n          (rst_n),

        // CPU Side Interface
        .cpu_req_valid  (cpu_req_valid),
        .cpu_req_ready  (dmem_req_ready),
        .cpu_addr       (dmem_addr),
        .cpu_write      (dmem_write_en),
        .cpu_wdata      (dmem_wdata),
        .cpu_byte_en    (4'b1111),
        .cpu_resp_valid (dmem_resp_valid),
        .cpu_rdata      (dmem_rdata),

        // Memory Side Interface
        .mem_req_valid  (mem_req_valid),
        .mem_req_ready  (mem_req_ready),
        .mem_write      (mem_write),
        .mem_addr       (mem_addr),
        .mem_wdata      (mem_wdata),
        .mem_byte_en    (mem_byte_en),
        .mem_resp_valid (mem_resp_valid),
        .mem_rdata      (mem_rdata)
    );

    // ========================================================================
    // 3. MAIN MEMORY MODEL INSTANCE (16KB Space)
    // ========================================================================
    main_memory #(
        .MEM_SIZE_WORDS(4096),
        .ADDR_WIDTH(32),
        .DATA_WIDTH(32)
    ) u_main_memory (
        .clk            (clk),
        .rst_n          (rst_n),

        .mem_req_valid  (mem_req_valid),
        .mem_req_ready  (mem_req_ready),
        .mem_write      (mem_write),
        .mem_addr       (mem_addr),
        .mem_wdata      (mem_wdata),
        .mem_byte_en    (mem_byte_en),
        .mem_resp_valid (mem_resp_valid),
        .mem_rdata      (mem_rdata)
    );

endmodule
