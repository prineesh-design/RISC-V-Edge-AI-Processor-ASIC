`timescale 1ns / 1ps

module hazard_unit (
    input  logic       id_ex_mem_read_i,
    input  logic [4:0] id_ex_rd_addr_i,

    input  logic [4:0] if_id_rs1_addr_i,
    input  logic [4:0] if_id_rs2_addr_i,

    input  logic       branch_taken_i,
    input  logic       dcache_stall_i,

    output logic       stall_if_o,
    output logic       stall_id_o,
    output logic       stall_ex_o,
    output logic       stall_mem_o,

    output logic       flush_id_o
);

    logic load_use_hazard;

    always_comb begin

        load_use_hazard =
            id_ex_mem_read_i &&
            (id_ex_rd_addr_i != 5'd0) &&
            (
                (id_ex_rd_addr_i == if_id_rs1_addr_i) ||
                (id_ex_rd_addr_i == if_id_rs2_addr_i)
            );

        // Default values
        stall_if_o  = 1'b0;
        stall_id_o  = 1'b0;
        stall_ex_o  = 1'b0;
        stall_mem_o = 1'b0;
        flush_id_o  = 1'b0;

        // ------------------------------------------------------------
        // LOAD-USE HAZARD
        // ------------------------------------------------------------
        // Keep PC and IF/ID fixed.
        // Flush ID/EX so that a bubble is inserted.
        if (load_use_hazard) begin
            stall_if_o = 1'b1;
            stall_id_o = 1'b1;
            flush_id_o = 1'b1;
        end

        // ------------------------------------------------------------
        // DATA CACHE STALL
        // ------------------------------------------------------------
        if (dcache_stall_i) begin
            stall_if_o  = 1'b1;
            stall_id_o  = 1'b1;
            stall_ex_o  = 1'b1;
            stall_mem_o = 1'b1;
        end

        // ------------------------------------------------------------
        // BRANCH / JUMP FLUSH
        // ------------------------------------------------------------
        if (branch_taken_i) begin
            flush_id_o = 1'b1;
        end

    end

endmodule
