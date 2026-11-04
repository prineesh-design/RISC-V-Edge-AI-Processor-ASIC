`timescale 1ns / 1ps

module main_memory #(
    parameter int MEM_SIZE_WORDS = 4096,
    parameter int ADDR_WIDTH     = 32,
    parameter int DATA_WIDTH     = 32
)(
    input logic clk,
    input logic rst_n,

    input logic        mem_req_valid,
    output logic       mem_req_ready,

    input logic        mem_write,
    input logic [31:0] mem_addr,
    input logic [31:0] mem_wdata,
    input logic [3:0]  mem_byte_en,

    output logic        mem_resp_valid,
    output logic [31:0] mem_rdata
);

localparam int WORD_ADDR_BITS = $clog2(MEM_SIZE_WORDS);

logic [DATA_WIDTH-1:0] mem_array [0:MEM_SIZE_WORDS-1];

logic [31:0] response_data_q;
logic        response_valid_q;

logic [WORD_ADDR_BITS-1:0] request_index;

assign request_index = mem_addr[WORD_ADDR_BITS+1:2];

assign mem_req_ready  = !response_valid_q;
assign mem_resp_valid = response_valid_q;
assign mem_rdata      = response_data_q;

initial begin
    for (int i = 0; i < MEM_SIZE_WORDS; i = i + 1)
        mem_array[i] = 32'h1000_0000 + (i * 4);
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        response_valid_q <= 1'b0;
        response_data_q  <= 32'b0;
    end
    else begin
        response_valid_q <= 1'b0;

        if (mem_req_valid && mem_req_ready) begin
            response_valid_q <= 1'b1;

            if (!mem_write) begin
                response_data_q <= mem_array[request_index];
            end
            else begin
                if (mem_byte_en[0])
                    mem_array[request_index][7:0] <= mem_wdata[7:0];

                if (mem_byte_en[1])
                    mem_array[request_index][15:8] <= mem_wdata[15:8];

                if (mem_byte_en[2])
                    mem_array[request_index][23:16] <= mem_wdata[23:16];

                if (mem_byte_en[3])
                    mem_array[request_index][31:24] <= mem_wdata[31:24];

                response_data_q <= 32'b0;
            end
        end
    end
end

function automatic logic [31:0] peek_memory(input logic [31:0] addr);
    logic [WORD_ADDR_BITS-1:0] idx;

    begin
        idx = addr[WORD_ADDR_BITS+1:2];
        peek_memory = mem_array[idx];
    end
endfunction

endmodule
