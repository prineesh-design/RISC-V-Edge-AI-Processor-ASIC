`timescale 1ns / 1ps

// ============================================================================
// Module: regfile
// Description:
//   32 x 32-bit RISC-V Register File
//
//   - 32 registers: x0 - x31
//   - x0 is hardwired to zero
//   - Two asynchronous read ports
//   - One synchronous write port
//   - Active-low asynchronous reset
//
// IMPORTANT:
//   Keep the internal array name "rf" unchanged.
//   The verification testbench accesses it hierarchically as:
//
//       u_top.u_riscv_core.u_regfile.rf[index]
//
// W415a fix:
//   The previous implementation assigned rf[0] <= 0 and also potentially
//   assigned rf[rd_addr_i] <= rd_data_i in the same always_ff block.
//   SpyGlass reported these as potentially overlapping assignments.
//
//   This version simply blocks writes to x0. Since reset initializes every
//   register to zero and x0 can never be written afterward, x0 remains zero
//   without requiring a second procedural assignment.
// ============================================================================

module regfile (
    input  logic        clk,
    input  logic        rst_n,

    // Read Port 1
    input  logic [4:0]  rs1_addr_i,
    output logic [31:0] rs1_data_o,

    // Read Port 2
    input  logic [4:0]  rs2_addr_i,
    output logic [31:0] rs2_data_o,

    // Write Port
    input  logic [4:0]  rd_addr_i,
    input  logic [31:0] rd_data_i,
    input  logic        we_i
);

    // =========================================================================
    // REGISTER STORAGE
    // =========================================================================
    // Keep this exact name "rf" because the testbench accesses:
    //
    //     u_top.u_riscv_core.u_regfile.rf[index]
    //
    logic [31:0] rf [0:31];

    integer i;

    // =========================================================================
    // SYNCHRONOUS WRITE / ASYNCHRONOUS RESET
    // =========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin

            // Reset all registers to zero.
            for (i = 0; i < 32; i = i + 1) begin
                rf[i] <= 32'b0;
            end

        end
        else begin

            // x0 is hardwired to zero:
            // never allow a write to register 0.
            //
            // Registers x1-x31 are written normally.
            if (we_i && (rd_addr_i != 5'b00000)) begin
                rf[rd_addr_i] <= rd_data_i;
            end
        end
    end

    // =========================================================================
    // ASYNCHRONOUS READ PORT 1
    // =========================================================================
    always_comb begin
        if (rs1_addr_i == 5'b00000)
            rs1_data_o = 32'b0;
        else
            rs1_data_o = rf[rs1_addr_i];
    end

    // =========================================================================
    // ASYNCHRONOUS READ PORT 2
    // =========================================================================
    always_comb begin
        if (rs2_addr_i == 5'b00000)
            rs2_data_o = 32'b0;
        else
            rs2_data_o = rf[rs2_addr_i];
    end

endmodule
