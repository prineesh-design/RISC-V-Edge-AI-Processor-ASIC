`timescale 1ns / 1ps

module cpu_dcache_tb;

    logic clk;
    logic rst_n;

    logic [31:0] imem_addr;
    logic [31:0] imem_rdata;

    int total_tests  = 0;
    int passed_tests = 0;
    int failed_tests = 0;

    logic [31:0] imem [0:1023];

    assign imem_rdata = imem[imem_addr[11:2]];

    riscv_core_dcache_top u_top (
        .clk          (clk),
        .rst_n        (rst_n),
        .imem_addr_o  (imem_addr),
        .imem_rdata_i (imem_rdata)
    );

    always #5 clk = ~clk;

    task automatic check_test(
        input string test_name,
        input logic [31:0] expected,
        input logic [31:0] actual
    );
        total_tests++;

        if (expected === actual) begin
            passed_tests++;

            $display(
                "[PASS] %s | Expected: 0x%08h, Actual: 0x%08h",
                test_name,
                expected,
                actual
            );
        end
        else begin
            failed_tests++;

            $display(
                "[FAIL] %s | Expected: 0x%08h, Actual: 0x%08h",
                test_name,
                expected,
                actual
            );
        end
    endtask

    initial begin

        for (int i = 0; i < 1024; i++) begin
            imem[i] = 32'h0000_0013;
        end

        // ================================================================
        // TEST 1/2/3/4/5 : ADDRESS 0x100
        // ================================================================

        // ADDI x1, x0, 0x100
        imem[0] = 32'h1000_0093;

        // LUI x2, 0xDEADC
        imem[1] = 32'hDEAD_C137;

        // ADDI x2, x2, -273
        // DEADC000 - 111 = DEADBEEF
        imem[2] = 32'hEEF1_0113;

        // SW x2, 0(x1)
        imem[3] = 32'h0020_A023;

        // LW x3, 0(x1)
        imem[4] = 32'h0000_A183;

        // LW x4, 0(x1)
        imem[5] = 32'h0000_A203;

        // ADD x5, x3, x4
        imem[6] = 32'h0041_82B3;

        // ================================================================
        // TEST 6 : ADDRESS 0x200
        // ================================================================

        // ADDI x10, x0, 0x200
        imem[7] = 32'h2000_0513;

        // LUI x11, 0xCAFEC
        imem[8] = 32'hCAFE_C5B7;

        // IMPORTANT:
        // ADDI x11, x11, -1346
        // CAFEC000 - 542 = CAFEBABE
        //
        // rd = x11, not x10
        imem[9] = 32'hABE5_8593;

        // SW x11, 0(x10)
        imem[10] = 32'h00B5_2023;

        // LW x12, 0(x10)
        imem[11] = 32'h0005_2603;

        // ================================================================
        // TEST 7 : MULTIPLE MEMORY OPERATIONS
        // ================================================================

        // ADDI x20, x0, 0x300
        imem[12] = 32'h3000_0A13;

        // ADDI x21, x0, 0x55
        imem[13] = 32'h0550_0A93;

        // SW x21, 0(x20)
        imem[14] = 32'h015A_2023;

        // SW x21, 4(x20)
        imem[15] = 32'h015A_2223;

        // LW x22, 0(x20)
        imem[16] = 32'h000A_2B03;

        // LW x23, 4(x20)
        imem[17] = 32'h004A_2B83;

    end

    initial begin

        logic [31:0] mem_val;

        clk   = 1'b0;
        rst_n = 1'b0;

        $display("");
        $display("========================================================");
        $display("STARTING CPU + L1 DATA CACHE INTEGRATION TEST SUITE");
        $display("========================================================");
        $display("");

        repeat (5) @(posedge clk);

        rst_n = 1'b1;

        #1;

        check_test(
            "TEST 1: CPU Core Reset Initialization",
            32'h0000_0000,
            u_top.u_riscv_core.u_regfile.rf[1]
        );

        // Run long enough for all cache/memory operations to complete.
        repeat (60) @(posedge clk);

        // Allow NBA assignments and combinational logic to settle.
        #1;

        // ================================================================
        // TEST 2
        // ================================================================

        mem_val = u_top.u_main_memory.peek_memory(32'h0000_0100);

        check_test(
            "TEST 2: SW Uncached Write-Through to Main Memory (0x100)",
            32'hDEAD_BEEF,
            mem_val
        );

        // ================================================================
        // TEST 3
        // ================================================================

        check_test(
            "TEST 3: LW Uncached (Cache Miss -> Refill -> Register x3)",
            32'hDEAD_BEEF,
            u_top.u_riscv_core.u_regfile.rf[3]
        );

        // ================================================================
        // TEST 4
        // ================================================================

        check_test(
            "TEST 4: LW Cached Address (Cache Hit -> Register x4)",
            32'hDEAD_BEEF,
            u_top.u_riscv_core.u_regfile.rf[4]
        );

        // ================================================================
        // TEST 5
        // ================================================================

        check_test(
            "TEST 5: Dependent ALU after LW (Hazard & Forwarding -> Register x5)",
            32'hBD5B_7DDE,
            u_top.u_riscv_core.u_regfile.rf[5]
        );

        // ================================================================
        // TEST 6A
        // ================================================================

        mem_val = u_top.u_main_memory.peek_memory(32'h0000_0200);

        check_test(
            "TEST 6A: SW (0x200) Write-Through Memory Check",
            32'hCAFE_BABE,
            mem_val
        );

        // ================================================================
        // TEST 6B
        // ================================================================

        check_test(
            "TEST 6B: LW (0x200) Register x12 Check",
            32'hCAFE_BABE,
            u_top.u_riscv_core.u_regfile.rf[12]
        );

        // ================================================================
        // TEST 7A
        // ================================================================

        check_test(
            "TEST 7A: Multiple Memory Operations (Load 1 -> x22)",
            32'h0000_0055,
            u_top.u_riscv_core.u_regfile.rf[22]
        );

        // ================================================================
        // TEST 7B
        // ================================================================

        check_test(
            "TEST 7B: Multiple Memory Operations (Load 2 -> x23)",
            32'h0000_0055,
            u_top.u_riscv_core.u_regfile.rf[23]
        );

        // ================================================================
        // FINAL RESULTS
        // ================================================================

        $display("");
        $display("========================================================");
        $display("FINAL INTEGRATION VERIFICATION RESULTS");
        $display("========================================================");

        $display("TOTAL TESTS : %0d", total_tests);
        $display("PASSED      : %0d", passed_tests);
        $display("FAILED      : %0d", failed_tests);

        $display("========================================================");

        if (failed_tests == 0) begin

            $display("");
            $display("ALL CPU + L1 D-CACHE TESTS PASSED");
            $display("");

        end
        else begin

            $display("");
            $display("[ERROR] SOME INTEGRATION TESTS FAILED");
            $display("");

        end

        $finish;

    end


always @(posedge clk) begin
    if (rst_n) begin
        if (u_top.u_riscv_core.mem_read_mem ||
            u_top.u_riscv_core.dmem_resp_valid_i ||
            u_top.u_riscv_core.reg_write_wb) begin

            $display("[PENDING_DEBUG] T=%0t pending_rd=%0d pending_regwrite=%b pending_read=%b pending_wbsel=%b",
                     $time,
                     u_top.u_riscv_core.mem_pending_rd_q,
                     u_top.u_riscv_core.mem_pending_reg_write_q,
                     u_top.u_riscv_core.mem_pending_read_q,
                     u_top.u_riscv_core.mem_pending_wb_sel_q);

            $display("[DCACHE_DEBUG] T=%0t PC=%h MEM_RD=%b RD_MEM=%0d WAIT=%b RESP=%b RDATA=%h RD_WB=%0d WB_EN=%b WB_DATA=%h",
                     $time,
                     u_top.u_riscv_core.pc_if,
                     u_top.u_riscv_core.mem_read_mem,
                     u_top.u_riscv_core.rd_addr_mem,
                     u_top.u_riscv_core.mem_wait_q,
                     u_top.u_riscv_core.dmem_resp_valid_i,
                     u_top.u_riscv_core.dmem_rdata_i,
                     u_top.u_riscv_core.rd_addr_wb,
                     u_top.u_riscv_core.reg_write_wb,
                     u_top.u_riscv_core.wb_data_wb);
        end
    end
end






// ============================================================================
// X4 PIPELINE CATCH MONITOR
// DEBUG ONLY - DOES NOT MODIFY DUT BEHAVIOR
// Tracks LW x4 through ID -> EX -> MEM -> WB.
// ============================================================================

always @(posedge clk) begin
    if (rst_n) begin

        // Exact LW x4 instruction is at PC = 0x14
        if (u_top.u_riscv_core.pc_id == 32'h00000014) begin
            $display("[X4_CATCH] T=%0t ID  PC=%h rs1=%0d rd=%0d memR=%b memW=%b regW=%b wbSel=%b",
                     $time,
                     u_top.u_riscv_core.pc_id,
                     u_top.u_riscv_core.rs1_addr_id,
                     u_top.u_riscv_core.rd_addr_id,
                     u_top.u_riscv_core.mem_read_id,
                     u_top.u_riscv_core.mem_write_id,
                     u_top.u_riscv_core.reg_write_id,
                     u_top.u_riscv_core.wb_sel_id);
        end

        // LW x4 in EX stage
        if (u_top.u_riscv_core.rd_addr_ex == 5'd4) begin
            $display("[X4_CATCH] T=%0t EX  PC=%h rd=%0d memR=%b memW=%b regW=%b wbSel=%b ALU=%h",
                     $time,
                     u_top.u_riscv_core.pc_ex,
                     u_top.u_riscv_core.rd_addr_ex,
                     u_top.u_riscv_core.mem_read_ex,
                     u_top.u_riscv_core.mem_write_ex,
                     u_top.u_riscv_core.reg_write_ex,
                     u_top.u_riscv_core.wb_sel_ex,
                     u_top.u_riscv_core.ex_result);
        end

        // rd=4 in MEM stage
        if (u_top.u_riscv_core.rd_addr_mem == 5'd4) begin
            $display("[X4_CATCH] T=%0t MEM rd=%0d memR=%b memW=%b regW=%b wbSel=%b ALU=%h WDATA=%h",
                     $time,
                     u_top.u_riscv_core.rd_addr_mem,
                     u_top.u_riscv_core.mem_read_mem,
                     u_top.u_riscv_core.mem_write_mem,
                     u_top.u_riscv_core.reg_write_mem,
                     u_top.u_riscv_core.wb_sel_mem,
                     u_top.u_riscv_core.alu_result_mem,
                     u_top.u_riscv_core.write_data_mem);
        end

        // rd=4 in WB stage
        if (u_top.u_riscv_core.rd_addr_wb == 5'd4) begin
            $display("[X4_CATCH] T=%0t WB  rd=%0d regW=%b wbSel=%b ALU=%h MEMDATA=%h WBDATA=%h",
                     $time,
                     u_top.u_riscv_core.rd_addr_wb,
                     u_top.u_riscv_core.reg_write_wb,
                     u_top.u_riscv_core.wb_sel_wb,
                     u_top.u_riscv_core.alu_result_wb,
                     u_top.u_riscv_core.mem_rdata_wb,
                     u_top.u_riscv_core.wb_data_wb);
        end

        // Pipeline control during the x4 transaction
        if (($time >= 130000) && ($time <= 230000)) begin
            $display("[X4_STATE] T=%0t PC_IF=%h stallIF=%b stallID=%b stallEX=%b stallMEM=%b flushID=%b memWait=%b dcacheStall=%b",
                     $time,
                     u_top.u_riscv_core.pc_if,
                     u_top.u_riscv_core.stall_if,
                     u_top.u_riscv_core.stall_id,
                     u_top.u_riscv_core.stall_ex,
                     u_top.u_riscv_core.stall_mem,
                     u_top.u_riscv_core.flush_id,
                     u_top.u_riscv_core.mem_wait_q,
                     u_top.u_riscv_core.dcache_stall);
        end

        // Pending transaction information for x4
        if (u_top.u_riscv_core.mem_pending_rd_q == 5'd4) begin
            $display("[X4_PENDING] T=%0t rd=%0d read=%b regW=%b wbSel=%b ALU=%h",
                     $time,
                     u_top.u_riscv_core.mem_pending_rd_q,
                     u_top.u_riscv_core.mem_pending_read_q,
                     u_top.u_riscv_core.mem_pending_reg_write_q,
                     u_top.u_riscv_core.mem_pending_wb_sel_q,
                     u_top.u_riscv_core.mem_pending_alu_result_q);
        end

    end
end

endmodule
