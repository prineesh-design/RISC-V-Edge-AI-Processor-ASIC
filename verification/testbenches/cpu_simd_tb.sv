`timescale 1ns / 1ps
`include "simd_defines.svh"

module cpu_simd_tb;

    logic clk;
    logic rst_n;

    logic [31:0] imem_addr;
    logic [31:0] imem_rdata;

    logic [31:0] dmem_addr;
    logic [31:0] dmem_wdata;
    logic        dmem_read_en;
    logic        dmem_write_en;
    logic [31:0] dmem_rdata;
    logic        dmem_req_ready;
    logic        dmem_resp_valid;

    logic [31:0] rom_mem [0:63];

    integer x1_pass;
    integer x2_pass;
    integer vrf_write_pass;
    integer vrf_read_pass;
    integer simd_pass;

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    assign imem_rdata = rom_mem[imem_addr[7:2]];

    riscv_core dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .imem_addr_o       (imem_addr),
        .imem_rdata_i      (imem_rdata),
        .dmem_addr_o       (dmem_addr),
        .dmem_wdata_o      (dmem_wdata),
        .dmem_read_en_o    (dmem_read_en),
        .dmem_write_en_o   (dmem_write_en),
        .dmem_rdata_i      (dmem_rdata),
        .dmem_req_ready_i  (dmem_req_ready),
        .dmem_resp_valid_i (dmem_resp_valid)
    );

    assign dmem_rdata      = 32'h0;
    assign dmem_req_ready  = 1'b1;
    assign dmem_resp_valid = 1'b0;

    initial begin

        for (int i = 0; i < 64; i = i + 1)
            rom_mem[i] = 32'h00000013;

        // x1 = 1
        rom_mem[0] = 32'h00100093;

        // x2 = 2
        rom_mem[1] = 32'h00200113;

        // VRF write operation
        // funct3 = 111
        // rd  = V8
        // rs1 = x1
        // rs2 = x2
        //
        // Current simd_accelerator_top uses funct3=111
        // to write VRF.
        rom_mem[2] = {7'b0000000,5'd2,5'd1,3'b111,5'd8,7'b0001011};

        // VRF write operation
        // rd = V9
        rom_mem[3] = {7'b0000000,5'd2,5'd1,3'b111,5'd9,7'b0001011};

        // VMAC8
        // rd  = x3
        // rs1 = V8
        // rs2 = V9
        rom_mem[4] = {7'b0000000,5'd9,5'd8,3'b000,5'd3,7'b0001011};

        rom_mem[5] = 32'h00000013;
        rom_mem[6] = 32'h00000013;
        rom_mem[7] = 32'h00000013;
        rom_mem[8] = 32'h00000013;
        rom_mem[9] = 32'h00000013;

        x1_pass        = 0;
        x2_pass        = 0;
        vrf_write_pass = 0;
        vrf_read_pass  = 0;
        simd_pass      = 0;

        rst_n = 1'b0;

        repeat (5)
            @(posedge clk);

        rst_n = 1'b1;

        repeat (20)
            @(posedge clk);

        $display("");
        $display("======================================================");
        $display("      CPU -> VRF -> SIMD -> CPU INTEGRATION TEST");
        $display("======================================================");

        if (x1_pass)
            $display("[PASS] x1 = 1 reached EX/WB path");
        else
            $display("[FAIL] x1 = 1 failed");

        if (x2_pass)
            $display("[PASS] x2 = 2 reached EX/WB path");
        else
            $display("[FAIL] x2 = 2 failed");

        if (vrf_write_pass)
            $display("[PASS] CPU successfully wrote SIMD VRF");
        else
            $display("[FAIL] CPU did not write SIMD VRF");

        if (vrf_read_pass)
            $display("[PASS] VMAC8 read non-zero data from VRF");
        else
            $display("[FAIL] VMAC8 VRF inputs are zero");

        if (simd_pass)
            $display("[PASS] SIMD result reached CPU writeback");
        else
            $display("[FAIL] SIMD result did not reach CPU");

        $display("======================================================");
        $display("");

        $finish;

    end

    always @(posedge clk) begin

        if (rst_n) begin

            #1;

            if (dut.wb_en_wb &&
                dut.wb_addr_wb == 5'd1 &&
                dut.wb_data_wb == 32'h00000001)
                x1_pass = 1;

            if (dut.wb_en_wb &&
                dut.wb_addr_wb == 5'd2 &&
                dut.wb_data_wb == 32'h00000002)
                x2_pass = 1;

            if (dut.simd_en_ex &&
                dut.funct3_ex == 3'b111) begin

                $display("");
                $display("[VRF WRITE]");
                $display("rs1=x%0d  A=%08h",
                         dut.rs1_addr_ex,
                         dut.alu_operand_a);
                $display("rs2=x%0d  B=%08h",
                         dut.rs2_addr_ex,
                         dut.alu_operand_b_fwd);
                $display("rd =x%0d",
                         dut.rd_addr_ex);

                vrf_write_pass = 1;

            end

            if (dut.simd_en_ex &&
                dut.funct3_ex == 3'b000) begin

                $display("");
                $display("[VMAC8]");
                $display("VRF A = %016h",
                         dut.u_simd_accelerator.vrf_rdata_a);
                $display("VRF B = %016h",
                         dut.u_simd_accelerator.vrf_rdata_b);
                $display("SIMD result = %08h",
                         dut.simd_scalar_result_ex);

                if ((dut.u_simd_accelerator.vrf_rdata_a != 64'h0) &&
                    (dut.u_simd_accelerator.vrf_rdata_b != 64'h0))
                    vrf_read_pass = 1;

            end

            if (dut.wb_en_wb &&
                dut.wb_addr_wb == 5'd3) begin

                $display("");
                $display("[SIMD WRITEBACK]");
                $display("x3 = %08h",
                         dut.wb_data_wb);

                simd_pass = 1;

            end

        end

    end

endmodule
