`timescale 1ns / 1ps

module forwarding_unit (
    input  logic [4:0] id_ex_rs1_addr_i,
    input  logic [4:0] id_ex_rs2_addr_i,

    input  logic       ex_mem_reg_write_i,
    input  logic [4:0] ex_mem_rd_addr_i,
    input  logic       ex_mem_mem_read_i,

    input  logic       mem_wb_reg_write_i,
    input  logic [4:0] mem_wb_rd_addr_i,

    // 00 = register file
    // 01 = MEM/WB
    // 10 = EX/MEM
    output logic [1:0] forward_a_o,
    output logic [1:0] forward_b_o
);

    always_comb begin

        forward_a_o = 2'b00;
        forward_b_o = 2'b00;

        // ============================================================
        // RS1 FORWARDING
        // ============================================================

        // EX/MEM forwarding is allowed ONLY for non-load instructions.
        //
        // For a LOAD, EX/MEM contains the memory ADDRESS.
        // The actual loaded data is not available until MEM/WB.
        //
        if (ex_mem_reg_write_i &&
            !ex_mem_mem_read_i &&
            (ex_mem_rd_addr_i != 5'b0) &&
            (ex_mem_rd_addr_i == id_ex_rs1_addr_i)) begin

            forward_a_o = 2'b10;

        end

        else if (mem_wb_reg_write_i &&
                 (mem_wb_rd_addr_i != 5'b0) &&
                 (mem_wb_rd_addr_i == id_ex_rs1_addr_i)) begin

            forward_a_o = 2'b01;

        end


        // ============================================================
        // RS2 FORWARDING
        // ============================================================

        if (ex_mem_reg_write_i &&
            !ex_mem_mem_read_i &&
            (ex_mem_rd_addr_i != 5'b0) &&
            (ex_mem_rd_addr_i == id_ex_rs2_addr_i)) begin

            forward_b_o = 2'b10;

        end

        else if (mem_wb_reg_write_i &&
                 (mem_wb_rd_addr_i != 5'b0) &&
                 (mem_wb_rd_addr_i == id_ex_rs2_addr_i)) begin

            forward_b_o = 2'b01;

        end

    end

endmodule
