`timescale 1ns / 1ps
`include "simd_defines.svh"

// ============================================================================
// Module: simd_vrf
// Description: Vector Register File (VRF) for SIMD Accelerator.
//              - 16 Vector Registers (v0 to v15), 64-bit width each.
//              - 2 Read Ports (rdata_a, rdata_b) with write-through bypass.
//              - 1 Write Port (wdata, we, 8-byte write strobe wstrb).
//              - Synthesis-friendly for Synopsys Design Compiler standard cell mapping.
// ============================================================================

module simd_vrf #(
    parameter int NUM_REGS   = 16,
    parameter int VEC_WIDTH  = 64,
    parameter int ADDR_WIDTH = 4
) (
    input  logic                   clk,
    input  logic                   rst_n,

    // Read Port A
    input  logic [ADDR_WIDTH-1:0]  raddr_a_i,
    output logic [VEC_WIDTH-1:0]   rdata_a_o,

    // Read Port B
    input  logic [ADDR_WIDTH-1:0]  raddr_b_i,
    output logic [VEC_WIDTH-1:0]   rdata_b_o,

    // Write Port
    input  logic                   we_i,
    input  logic [ADDR_WIDTH-1:0]  waddr_i,
    input  logic [7:0]             wstrb_i,    // Byte enable strobe (8 bytes for 64-bit word)
    input  logic [VEC_WIDTH-1:0]   wdata_i
);

    // 16 x 64-bit vector registers
    logic [VEC_WIDTH-1:0] v_registers [NUM_REGS-1:0];

    // Read Port A with Write-Through Bypass
    always_comb begin
        if (we_i && (waddr_i == raddr_a_i)) begin
            for (int b = 0; b < 8; b++) begin
                rdata_a_o[b*8 +: 8] = wstrb_i[b] ? wdata_i[b*8 +: 8] : v_registers[raddr_a_i][b*8 +: 8];
            end
        end else begin
            rdata_a_o = v_registers[raddr_a_i];
        end
    end

    // Read Port B with Write-Through Bypass
    always_comb begin
        if (we_i && (waddr_i == raddr_b_i)) begin
            for (int b = 0; b < 8; b++) begin
                rdata_b_o[b*8 +: 8] = wstrb_i[b] ? wdata_i[b*8 +: 8] : v_registers[raddr_b_i][b*8 +: 8];
            end
        end else begin
            rdata_b_o = v_registers[raddr_b_i];
        end
    end

    // Synchronous Write with Byte Strobe
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < NUM_REGS; i++) begin
                v_registers[i] <= 64'h0;
            end
        end else begin
            if (we_i) begin
                for (int b = 0; b < 8; b++) begin
                    if (wstrb_i[b]) begin
                        v_registers[waddr_i][b*8 +: 8] <= wdata_i[b*8 +: 8];
                    end
                end
            end
        end
    end

endmodule
