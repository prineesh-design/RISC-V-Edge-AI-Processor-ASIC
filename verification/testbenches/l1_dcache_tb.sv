// ============================================================================
// File: C:/user_project/sim/testbench/l1_dcache_tb.sv
// Description: Comprehensive Self-Checking SystemVerilog Testbench for L1 Data
//              Cache & Main Memory Subsystem Verification (12 Test Cases).
// ============================================================================

`timescale 1ns / 1ps

module l1_dcache_tb;

    // Clock and Reset
    logic clk;
    logic rst_n;

    // CPU Side Interface
    logic        cpu_req_valid;
    logic        cpu_req_ready;
    logic [31:0] cpu_addr;
    logic        cpu_write;
    logic [31:0] cpu_wdata;
    logic [3:0]  cpu_byte_en;
    logic        cpu_resp_valid;
    logic [31:0] cpu_rdata;

    // Main Memory Side Interface
    logic        mem_req_valid;
    logic        mem_req_ready;
    logic        mem_write;
    logic [31:0] mem_addr;
    logic [31:0] mem_wdata;
    logic [3:0]  mem_byte_en;
    logic        mem_resp_valid;
    logic [31:0] mem_rdata;

    // Test Counters
    int total_tests  = 0;
    int passed_tests = 0;
    int failed_tests = 0;

    // Instantiate L1 Data Cache (DUT)
    l1_dcache #(
        .CACHE_LINES(16),
        .ADDR_WIDTH(32),
        .DATA_WIDTH(32)
    ) u_dcache (
        .clk            (clk),
        .rst_n          (rst_n),
        .cpu_req_valid  (cpu_req_valid),
        .cpu_req_ready  (cpu_req_ready),
        .cpu_addr       (cpu_addr),
        .cpu_write      (cpu_write),
        .cpu_wdata      (cpu_wdata),
        .cpu_byte_en    (cpu_byte_en),
        .cpu_resp_valid (cpu_resp_valid),
        .cpu_rdata      (cpu_rdata),
        .mem_req_valid  (mem_req_valid),
        .mem_req_ready  (mem_req_ready),
        .mem_write      (mem_write),
        .mem_addr       (mem_addr),
        .mem_wdata      (mem_wdata),
        .mem_byte_en    (mem_byte_en),
        .mem_resp_valid (mem_resp_valid),
        .mem_rdata      (mem_rdata)
    );

    // Instantiate Main Memory Model (4096 x 32-bit words = 16KB space)
    main_memory #(
        .MEM_SIZE_WORDS(4096),
        .ADDR_WIDTH(32),
        .DATA_WIDTH(32)
    ) u_main_mem (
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

    // 100 MHz Clock Generation (10ns period)
    always #5 clk = ~clk;

    // Helper task to apply reset
    task automatic apply_reset();
        rst_n         <= 1'b0;
        cpu_req_valid <= 1'b0;
        cpu_addr      <= 32'b0;
        cpu_write     <= 1'b0;
        cpu_wdata     <= 32'b0;
        cpu_byte_en   <= 4'b0;
        repeat (3) @(posedge clk);
        rst_n         <= 1'b1;
        @(posedge clk);
    endtask

    // CPU Read Access Task
    task automatic do_cpu_read(
        input  logic [31:0] addr,
        output logic [31:0] rdata,
        output int          cycles_taken
    );
        int start_cycle;
        start_cycle = $time;
        
        @(posedge clk);
        while (!cpu_req_ready) @(posedge clk);

        cpu_req_valid <= 1'b1;
        cpu_addr      <= addr;
        cpu_write     <= 1'b0;
        cpu_wdata     <= 32'b0;
        cpu_byte_en   <= 4'b1111;

        @(posedge clk);
        cpu_req_valid <= 1'b0;

        while (!cpu_resp_valid) @(posedge clk);
        rdata = cpu_rdata;
        cycles_taken = ($time - start_cycle) / 10;
    endtask

    // CPU Write Access Task
    task automatic do_cpu_write(
        input logic [31:0] addr,
        input logic [31:0] wdata,
        input logic [3:0]  byte_en = 4'b1111
    );
        @(posedge clk);
        while (!cpu_req_ready) @(posedge clk);

        cpu_req_valid <= 1'b1;
        cpu_addr      <= addr;
        cpu_write     <= 1'b1;
        cpu_wdata     <= wdata;
        cpu_byte_en   <= byte_en;

        @(posedge clk);
        cpu_req_valid <= 1'b0;

        while (!cpu_resp_valid) @(posedge clk);
    endtask

    // Test Evaluation Helper
    task automatic check_test(
        input string test_name,
        input logic [31:0] expected,
        input logic [31:0] actual
    );
        total_tests++;
        if (expected === actual) begin
            passed_tests++;
            $display("[PASS] %s | Expected: 0x%08h, Actual: 0x%08h", test_name, expected, actual);
        end else begin
            failed_tests++;
            $display("[FAIL] %s | Expected: 0x%08h, Actual: 0x%08h", test_name, expected, actual);
        end
    endtask

    // ========================================================================
    // MAIN VERIFICATION TEST SUITE
    // ========================================================================
    initial begin
        logic [31:0] read_val;
        int latency;
        logic [31:0] mem_peek_val;

        clk = 0;
        $display("\n========================================================");
        $display("STARTING L1 DATA CACHE VERIFICATION TEST SUITE");
        $display("========================================================\n");

        // --------------------------------------------------------------------
        // TEST 1: Reset verification
        // --------------------------------------------------------------------
        apply_reset();
        check_test("TEST 1: Reset Ready Signal Verification", 32'h0000_0001, {31'b0, cpu_req_ready});

        // --------------------------------------------------------------------
        // TEST 2: First read from an address (Cache MISS -> Refill)
        // Expected: Main memory initialized value for 0x0000_1000 = 0x1000_1000
        // --------------------------------------------------------------------
        do_cpu_read(32'h0000_1000, read_val, latency);
        mem_peek_val = u_main_mem.peek_memory(32'h0000_1000);
        check_test("TEST 2: First Read (Cache Miss -> Memory Refill)", mem_peek_val, read_val);

        // --------------------------------------------------------------------
        // TEST 3: Read the same address again (Cache HIT)
        // Expected: Immediate Hit, matching previous data
        // --------------------------------------------------------------------
        do_cpu_read(32'h0000_1000, read_val, latency);
        check_test("TEST 3: Second Read Same Address (Cache Hit)", mem_peek_val, read_val);

        // --------------------------------------------------------------------
        // TEST 4: Write to an address (Write-through to main memory)
        // --------------------------------------------------------------------
        do_cpu_write(32'h0000_1000, 32'hDEAD_BEEF, 4'b1111);
        mem_peek_val = u_main_mem.peek_memory(32'h0000_1000);
        check_test("TEST 4: Write Address (Main Memory Write-Through Check)", 32'hDEAD_BEEF, mem_peek_val);

        // --------------------------------------------------------------------
        // TEST 5: Read-after-write
        // --------------------------------------------------------------------
        do_cpu_read(32'h0000_1000, read_val, latency);
        check_test("TEST 5: Read-After-Write (Cache Hit returning written data)", 32'hDEAD_BEEF, read_val);

        // --------------------------------------------------------------------
        // TEST 6: Multiple non-conflicting addresses
        // --------------------------------------------------------------------
        do_cpu_write(32'h0000_1004, 32'h1111_2222, 4'b1111);
        do_cpu_write(32'h0000_1008, 32'h3333_4444, 4'b1111);
        do_cpu_write(32'h0000_100C, 32'h5555_6666, 4'b1111);

        do_cpu_read(32'h0000_1004, read_val, latency);
        check_test("TEST 6A: Multiple Addresses Read (0x1004)", 32'h1111_2222, read_val);
        do_cpu_read(32'h0000_1008, read_val, latency);
        check_test("TEST 6B: Multiple Addresses Read (0x1008)", 32'h3333_4444, read_val);
        do_cpu_read(32'h0000_100C, read_val, latency);
        check_test("TEST 6C: Multiple Addresses Read (0x100C)", 32'h5555_6666, read_val);

        // --------------------------------------------------------------------
        // TEST 7: Two addresses mapping to different cache lines
        // Address A: 0x0000_1000 (Index 0), Address B: 0x0000_1004 (Index 1)
        // --------------------------------------------------------------------
        do_cpu_read(32'h0000_1000, read_val, latency);
        check_test("TEST 7A: Line 0 Concurrent Read Check", 32'hDEAD_BEEF, read_val);
        do_cpu_read(32'h0000_1004, read_val, latency);
        check_test("TEST 7B: Line 1 Concurrent Read Check", 32'h1111_2222, read_val);

        // --------------------------------------------------------------------
        // TEST 8: Two addresses mapping to the SAME cache line (Eviction / Replacement)
        // Address A: 0x0000_1000 (Index 0, Tag 0x000040)
        // Address B: 0x0000_2000 (Index 0, Tag 0x000080)
        // --------------------------------------------------------------------
        do_cpu_write(32'h0000_2000, 32'hCAFE_BABE, 4'b1111); // Overwrites Line 0 entry
        do_cpu_read(32'h0000_2000, read_val, latency);
        check_test("TEST 8A: Cache Line Eviction & Replacement Read (0x2000)", 32'hCAFE_BABE, read_val);

        do_cpu_read(32'h0000_1000, read_val, latency); // Re-fetches 0x1000 from main memory
        check_test("TEST 8B: Cache Line Evicted Line Re-fetch (0x1000)", 32'hDEAD_BEEF, read_val);

        // --------------------------------------------------------------------
        // TEST 9: Cache reset invalidates entries
        // --------------------------------------------------------------------
        apply_reset();
        // After reset, 0x0000_1000 should cause a MISS and fetch updated memory value (0xDEAD_BEEF)
        do_cpu_read(32'h0000_1000, read_val, latency);
        check_test("TEST 9: Post-Reset Read (Valid Bit Cleared -> Re-fetch)", 32'hDEAD_BEEF, read_val);

        // --------------------------------------------------------------------
        // TEST 10: Boundary addresses
        // Test lower bound (0x0000_0000) and upper bound (0x0000_0FFC)
        // --------------------------------------------------------------------
        do_cpu_write(32'h0000_0000, 32'hAAAA_5555, 4'b1111);
        do_cpu_read(32'h0000_0000, read_val, latency);
        check_test("TEST 10A: Boundary Address Read (0x0000_0000)", 32'hAAAA_5555, read_val);

        do_cpu_write(32'h0000_0FFC, 32'h5555_AAAA, 4'b1111);
        do_cpu_read(32'h0000_0FFC, read_val, latency);
        check_test("TEST 10B: Boundary Address Read (0x0000_0FFC)", 32'h5555_AAAA, read_val);

        // --------------------------------------------------------------------
        // TEST 11: Back-to-back reads
        // --------------------------------------------------------------------
        do_cpu_read(32'h0000_0000, read_val, latency);
        check_test("TEST 11A: Back-to-Back Read 1 (Hit)", 32'hAAAA_5555, read_val);
        do_cpu_read(32'h0000_0FFC, read_val, latency);
        check_test("TEST 11B: Back-to-Back Read 2 (Hit)", 32'h5555_AAAA, read_val);

        // --------------------------------------------------------------------
        // TEST 12: Back-to-back writes
        // --------------------------------------------------------------------
        do_cpu_write(32'h0000_0010, 32'h1234_5678, 4'b1111);
        do_cpu_write(32'h0000_0014, 32'h8765_4321, 4'b1111);
        do_cpu_read(32'h0000_0010, read_val, latency);
        check_test("TEST 12A: Back-to-Back Write Verification 1", 32'h1234_5678, read_val);
        do_cpu_read(32'h0000_0014, read_val, latency);
        check_test("TEST 12B: Back-to-Back Write Verification 2", 32'h8765_4321, read_val);

        // --------------------------------------------------------------------
        // FINAL SUMMARY DISPLAY
        // --------------------------------------------------------------------
        $display("\n========================================================");
        $display("FINAL VERIFICATION RESULTS");
        $display("========================================================");
        $display("TOTAL TESTS : %0d", total_tests);
        $display("PASSED      : %0d", passed_tests);
        $display("FAILED      : %0d", failed_tests);
        $display("========================================================");

        if (failed_tests == 0) begin
            $display("\nALL L1 DATA CACHE TESTS PASSED\n");
        end else begin
            $display("\n[ERROR] SOME L1 DATA CACHE TESTS FAILED\n");
        end

        $finish;
    end

endmodule
