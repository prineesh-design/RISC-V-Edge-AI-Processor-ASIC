`timescale 1ns / 1ps

module regfile_tb;
    logic        clk, rst_n;
    logic [4:0]  rs1_addr, rs2_addr, rd_addr;
    logic [31:0] rs1_data, rs2_data, rd_data;
    logic        we;

    regfile dut (
        .clk(clk), .rst_n(rst_n),
        .rs1_addr_i(rs1_addr), .rs1_data_o(rs1_data),
        .rs2_addr_i(rs2_addr), .rs2_data_o(rs2_data),
        .rd_addr_i(rd_addr), .rd_data_i(rd_data), .we_i(we)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        $display("Starting Register File Unit Test...");
        rst_n = 0; we = 0; #15; rst_n = 1;

        // Test 1: Write to x5 and read it back
        rd_addr = 5'd5; rd_data = 32'hDEADBEEF; we = 1; #10;
        we = 0; rs1_addr = 5'd5; #10;
        if (rs1_data !== 32'hDEADBEEF) $display("FAIL: Write/Read x5 failed.");

        // Test 2: Try writing to x0 (should stay 0)
        rd_addr = 5'd0; rd_data = 32'hFFFFFFFF; we = 1; #10;
        we = 0; rs1_addr = 5'd0; #10;
        if (rs1_data !== 32'h0) $display("FAIL: x0 was overwritten!");

        $display("Register File Unit Test Finished.");
        $finish;
    end
endmodule
