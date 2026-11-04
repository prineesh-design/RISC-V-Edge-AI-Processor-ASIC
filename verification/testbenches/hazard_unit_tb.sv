`timescale 1ns / 1ps

module hazard_unit_tb;

    logic       id_ex_mem_read;
    logic [4:0] id_ex_rd_addr;
    logic [4:0] if_id_rs1_addr;
    logic [4:0] if_id_rs2_addr;

    logic       branch_taken;
    logic       dcache_stall;

    logic       stall_if;
    logic       stall_id;
    logic       stall_ex;
    logic       stall_mem;
    logic       flush_id;

    hazard_unit dut (
        .id_ex_mem_read_i (id_ex_mem_read),
        .id_ex_rd_addr_i  (id_ex_rd_addr),
        .if_id_rs1_addr_i (if_id_rs1_addr),
        .if_id_rs2_addr_i (if_id_rs2_addr),
        .branch_taken_i   (branch_taken),
        .dcache_stall_i   (dcache_stall),

        .stall_if_o       (stall_if),
        .stall_id_o       (stall_id),
        .stall_ex_o       (stall_ex),
        .stall_mem_o      (stall_mem),
        .flush_id_o       (flush_id)
    );

    initial begin

        $display("==========================================");
        $display("       HAZARD UNIT TEST START");
        $display("==========================================");

        // ------------------------------------------------------------
        // Default
        // ------------------------------------------------------------
        id_ex_mem_read  = 1'b0;
        id_ex_rd_addr   = 5'd0;
        if_id_rs1_addr  = 5'd1;
        if_id_rs2_addr  = 5'd2;
        branch_taken    = 1'b0;
        dcache_stall    = 1'b0;

        #10;

        // ------------------------------------------------------------
        // TEST 1: Branch Flush
        // ------------------------------------------------------------
        branch_taken = 1'b1;
        #10;

        if (flush_id !== 1'b1)
            $display("[FAIL] Branch flush");
        else
            $display("[PASS] Branch flush");

        branch_taken = 1'b0;
        #10;

        // ------------------------------------------------------------
        // TEST 2: Load-Use Hazard
        // ------------------------------------------------------------
        id_ex_mem_read = 1'b1;
        id_ex_rd_addr  = 5'd5;
        if_id_rs1_addr = 5'd5;

        #10;

        if (stall_if !== 1'b1)
            $display("[FAIL] Load-use stall IF");
        else
            $display("[PASS] Load-use stall IF");

        if (stall_id !== 1'b1)
            $display("[FAIL] Load-use stall ID");
        else
            $display("[PASS] Load-use stall ID");

        if (flush_id !== 1'b1)
            $display("[FAIL] Load-use flush ID/EX");
        else
            $display("[PASS] Load-use flush ID/EX");

        // ------------------------------------------------------------
        // TEST 3: No Hazard
        // ------------------------------------------------------------
        id_ex_mem_read = 1'b0;
        id_ex_rd_addr  = 5'd5;
        if_id_rs1_addr = 5'd6;
        if_id_rs2_addr = 5'd7;

        #10;

        if (stall_if !== 1'b0 || stall_id !== 1'b0)
            $display("[FAIL] No-hazard case");
        else
            $display("[PASS] No-hazard case");

        $display("==========================================");
        $display("       HAZARD UNIT TEST FINISHED");
        $display("==========================================");

        $finish;

    end

endmodule
