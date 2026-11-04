`timescale 1ns / 1ps

module l1_dcache #(
    parameter int CACHE_LINES = 16,
    parameter int ADDR_WIDTH  = 32,
    parameter int DATA_WIDTH  = 32
)(
    input  logic        clk,
    input  logic        rst_n,

    // ================================================================
    // CPU SIDE
    // ================================================================

    input  logic        cpu_req_valid,
    output logic        cpu_req_ready,

    input  logic [31:0] cpu_addr,
    input  logic        cpu_write,
    input  logic [31:0] cpu_wdata,
    input  logic [3:0]  cpu_byte_en,

    output logic        cpu_resp_valid,
    output logic [31:0] cpu_rdata,

    // ================================================================
    // MAIN MEMORY SIDE
    // ================================================================

    output logic        mem_req_valid,
    input  logic        mem_req_ready,

    output logic        mem_write,
    output logic [31:0] mem_addr,
    output logic [31:0] mem_wdata,
    output logic [3:0]  mem_byte_en,

    input  logic        mem_resp_valid,
    input  logic [31:0] mem_rdata
);

    // ================================================================
    // CACHE PARAMETERS
    // ================================================================

    localparam int OFFSET_BITS = 2;
    localparam int INDEX_BITS  = $clog2(CACHE_LINES);
    localparam int TAG_BITS    = ADDR_WIDTH
                               - OFFSET_BITS
                               - INDEX_BITS;

    // ================================================================
    // CACHE STORAGE
    // ================================================================

    logic                  valid_array [0:CACHE_LINES-1];
    logic [TAG_BITS-1:0]   tag_array   [0:CACHE_LINES-1];
    logic [DATA_WIDTH-1:0] data_array  [0:CACHE_LINES-1];

    // ================================================================
    // FSM
    // ================================================================

    typedef enum logic [2:0] {
        IDLE,
        READ_REQ,
        READ_WAIT,
        WRITE_REQ,
        WRITE_WAIT
    } state_t;

    state_t state_q;

    // ================================================================
    // SAVED CPU REQUEST
    // ================================================================

    logic [31:0] req_addr_q;
    logic        req_write_q;
    logic [31:0] req_wdata_q;
    logic [3:0]  req_byte_en_q;

    // ================================================================
    // REGISTERED CPU RESPONSE
    // ================================================================

    logic        cpu_resp_valid_q;
    logic [31:0] cpu_rdata_q;

    assign cpu_resp_valid = cpu_resp_valid_q;
    assign cpu_rdata      = cpu_rdata_q;

    // ================================================================
    // ADDRESS DECODE
    // ================================================================

    logic [INDEX_BITS-1:0] cpu_index;
    logic [TAG_BITS-1:0]   cpu_tag;

    logic [INDEX_BITS-1:0] req_index;
    logic [TAG_BITS-1:0]   req_tag;

    logic cache_hit;

    assign cpu_index =
        cpu_addr[OFFSET_BITS + INDEX_BITS - 1 : OFFSET_BITS];

    assign cpu_tag =
        cpu_addr[ADDR_WIDTH-1 : OFFSET_BITS + INDEX_BITS];

    assign req_index =
        req_addr_q[OFFSET_BITS + INDEX_BITS - 1 : OFFSET_BITS];

    assign req_tag =
        req_addr_q[ADDR_WIDTH-1 : OFFSET_BITS + INDEX_BITS];

    assign cache_hit =
        valid_array[cpu_index] &&
        (tag_array[cpu_index] == cpu_tag);

    // ================================================================
    // CPU READY
    //
    // Only accept a request when:
    //
    //   1. Cache is idle
    //   2. Previous CPU response is no longer pending
    //
    // ================================================================

    always_comb begin

        cpu_req_ready = 1'b0;

        if ((state_q == IDLE) &&
            !cpu_resp_valid_q) begin

            cpu_req_ready = 1'b1;

        end

    end

    // ================================================================
    // MAIN MEMORY OUTPUTS
    // ================================================================

    always_comb begin

        mem_req_valid = 1'b0;
        mem_write     = 1'b0;
        mem_addr      = 32'b0;
        mem_wdata     = 32'b0;
        mem_byte_en   = 4'b0000;

        case (state_q)

            READ_REQ: begin

                mem_req_valid = 1'b1;
                mem_write     = 1'b0;
                mem_addr      = req_addr_q;
                mem_wdata     = 32'b0;
                mem_byte_en   = 4'b1111;

            end

            WRITE_REQ: begin

                mem_req_valid = 1'b1;
                mem_write     = 1'b1;
                mem_addr      = req_addr_q;
                mem_wdata     = req_wdata_q;
                mem_byte_en   = req_byte_en_q;

            end

            default: begin

                mem_req_valid = 1'b0;
                mem_write     = 1'b0;
                mem_addr      = 32'b0;
                mem_wdata     = 32'b0;
                mem_byte_en   = 4'b0000;

            end

        endcase

    end

    // ================================================================
    // CACHE FSM
    // ================================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state_q <= IDLE;

            req_addr_q    <= 32'b0;
            req_write_q   <= 1'b0;
            req_wdata_q   <= 32'b0;
            req_byte_en_q <= 4'b0;

            cpu_resp_valid_q <= 1'b0;
            cpu_rdata_q      <= 32'b0;

            for (int i = 0; i < CACHE_LINES; i = i + 1) begin

                valid_array[i] <= 1'b0;
                tag_array[i]   <= '0;
                data_array[i]  <= '0;

            end

        end
        else begin

            // --------------------------------------------------------
            // CPU response is a one-cycle registered pulse.
            // --------------------------------------------------------

            cpu_resp_valid_q <= 1'b0;

            case (state_q)

                // ====================================================
                // IDLE
                // ====================================================

                IDLE: begin

                    if (cpu_req_valid && cpu_req_ready) begin

                        // ------------------------------------------------
                        // READ
                        // ------------------------------------------------

                        if (!cpu_write) begin

                            // READ HIT
                            if (cache_hit) begin

                                cpu_rdata_q      <= data_array[cpu_index];
                                cpu_resp_valid_q <= 1'b1;

                                state_q <= IDLE;

                            end

                            // READ MISS
                            else begin

                                req_addr_q    <= cpu_addr;
                                req_write_q   <= 1'b0;
                                req_wdata_q   <= 32'b0;
                                req_byte_en_q <= 4'b1111;

                                state_q <= READ_REQ;

                            end

                        end

                        // ------------------------------------------------
                        // WRITE
                        // ------------------------------------------------

                        else begin

                            req_addr_q    <= cpu_addr;
                            req_write_q   <= 1'b1;
                            req_wdata_q   <= cpu_wdata;
                            req_byte_en_q <= cpu_byte_en;

                            // Write-through cache update
                            if (cache_hit) begin

                                if (cpu_byte_en[0])
                                    data_array[cpu_index][7:0]
                                        <= cpu_wdata[7:0];

                                if (cpu_byte_en[1])
                                    data_array[cpu_index][15:8]
                                        <= cpu_wdata[15:8];

                                if (cpu_byte_en[2])
                                    data_array[cpu_index][23:16]
                                        <= cpu_wdata[23:16];

                                if (cpu_byte_en[3])
                                    data_array[cpu_index][31:24]
                                        <= cpu_wdata[31:24];

                            end

                            // Always write through to main memory
                            state_q <= WRITE_REQ;

                        end

                    end

                end

                // ====================================================
                // READ REQUEST
                // ====================================================

                READ_REQ: begin

                    if (mem_req_valid && mem_req_ready) begin

                        state_q <= READ_WAIT;

                    end

                end

                // ====================================================
                // READ WAIT
                // ====================================================

                READ_WAIT: begin

                    if (mem_resp_valid) begin

                        // Refill cache
                        valid_array[req_index] <= 1'b1;
                        tag_array[req_index]   <= req_tag;
                        data_array[req_index]  <= mem_rdata;

                        // Return data to CPU
                        cpu_rdata_q      <= mem_rdata;
                        cpu_resp_valid_q <= 1'b1;

                        state_q <= IDLE;

                    end

                end

                // ====================================================
                // WRITE REQUEST
                // ====================================================

                WRITE_REQ: begin

                    if (mem_req_valid && mem_req_ready) begin

                        state_q <= WRITE_WAIT;

                    end

                end

                // ====================================================
                // WRITE WAIT
                // ====================================================

                WRITE_WAIT: begin

                    if (mem_resp_valid) begin

                        // Store has completed.
                        cpu_rdata_q      <= 32'b0;
                        cpu_resp_valid_q <= 1'b1;

                        state_q <= IDLE;

                    end

                end

                default: begin

                    state_q <= IDLE;

                end

            endcase

        end

    end

endmodule
