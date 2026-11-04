`timescale 1ns / 1ps

module forwarding_unit_tb;

    logic [4:0] id_ex_rs1_addr;
    logic [4:0] id_ex_rs2_addr;

    logic       ex_mem_reg_write;
    logic [4:0] ex_mem_rd_addr;
    logic       ex_mem_mem_read;

    logic       mem_wb_reg_write;
    logic [4:0] mem_wb_rd_addr;

    logic [1:0] forward_a;
    logic [1:0] forward_b;

    forwarding_unit dut (
        .id_ex_rs1_addr_i  (id_ex_rs1_addr),
        .id_ex_rs2_addr_i  (id_ex_rs2_addr),

        .ex_mem_reg_write_i(ex_mem_reg_write),
        .ex_mem_rd_addr_i  (ex_mem_rd_addr),
        .ex_mem_mem_read_i (ex_mem_mem_read),

        .mem_wb_reg_write_i(mem_wb_reg_write),
        .mem_wb_rd_addr_i  (mem_wb_rd_addr),

        .forward_a_o       (forward_a),
        .forward_b_o       (forward_b)
    );

    initial begin

        $display("==========================================");
        $display("      FORWARDING UNIT TEST START");
        $display("==========================================");

        // ------------------------------------------------------------
        // Default
        // ------------------------------------------------------------
        id_ex_rs1_addr   = 5'd1;
        id_ex_rs2_addr   = 5'd2;

        ex_mem_reg_write = 1'b0;
        ex_mem_rd_addr   = 5'd0;
        ex_mem_mem_read  = 1'b0;

        mem_wb_reg_write = 1'b0;
        mem_wb_rd_addr   = 5'd0;

        #10;

        // ------------------------------------------------------------
        // TEST 1: EX/MEM -> RS1
        // ------------------------------------------------------------
        ex_mem_reg_write = 1'b1;
        ex_mem_rd_addr   = 5'd1;
        ex_mem_mem_read  = 1'b0;

        #10;

        if (forward_a !== 2'b10)
            $display("[FAIL] EX-to-EX forwarding A");
        else
            $display("[PASS] EX-to-EX forwarding A");

        // ------------------------------------------------------------
        // TEST 2: MEM/WB -> RS2
        // ------------------------------------------------------------
        ex_mem_reg_write = 1'b0;
        ex_mem_rd_addr   = 5'd0;

        mem_wb_reg_write = 1'b1;
        mem_wb_rd_addr   = 5'd2;

        #10;

        if (forward_b !== 2'b01)
            $display("[FAIL] MEM-to-EX forwarding B");
        else
            $display("[PASS] MEM-to-EX forwarding B");

        // ------------------------------------------------------------
        // TEST 3: LOAD must NOT forward from EX/MEM
        // ------------------------------------------------------------
        id_ex_rs1_addr   = 5'd3;

        ex_mem_reg_write = 1'b1;
        ex_mem_rd_addr   = 5'd3;
        ex_mem_mem_read  = 1'b1;

        mem_wb_reg_write = 1'b0;
        mem_wb_rd_addr   = 5'd0;

        #10;

        if (forward_a !== 2'b00)
            $display("[FAIL] EX/MEM load incorrectly forwarded");
        else
            $display("[PASS] EX/MEM load not forwarded");

        $display("==========================================");
        $display("      FORWARDING UNIT TEST FINISHED");
        $display("==========================================");

        $finish;

    end

endmodule
