//=============================================================================
// Module: sync_fifo
// Description: Parameterized Synchronous FIFO with full/empty status flags,
//              almost-full/almost-empty indicators, overflow/underflow
//              error detection, and occupancy count.
//
// Parameters:
//   DATA_WIDTH  - Width of the data bus (default: 8)
//   FIFO_DEPTH  - Number of entries in the FIFO (default: 16, must be power of 2)
//   ALMOST_FULL_THRESHOLD  - Threshold for almost_full flag  (default: FIFO_DEPTH - 2)
//   ALMOST_EMPTY_THRESHOLD - Threshold for almost_empty flag (default: 2)
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================

module sync_fifo #(
    parameter int DATA_WIDTH              = 8,
    parameter int FIFO_DEPTH              = 16,
    parameter int ALMOST_FULL_THRESHOLD   = FIFO_DEPTH - 2,
    parameter int ALMOST_EMPTY_THRESHOLD  = 2
) (
    // Clock & Reset
    input  logic                    clk,
    input  logic                    rst_n,       // Active-low synchronous reset

    // Write Interface
    input  logic                    wr_en,       // Write enable
    input  logic [DATA_WIDTH-1:0]   wr_data,     // Write data

    // Read Interface
    input  logic                    rd_en,       // Read enable
    output logic [DATA_WIDTH-1:0]   rd_data,     // Read data

    // Status Flags
    output logic                    full,
    output logic                    empty,
    output logic                    almost_full,
    output logic                    almost_empty,

    // Error Flags
    output logic                    overflow,    // Write attempted when full
    output logic                    underflow,   // Read attempted when empty

    // Occupancy
    output logic [$clog2(FIFO_DEPTH):0] count    // Number of valid entries
);

    //=========================================================================
    // Local Parameters
    //=========================================================================
    localparam int ADDR_WIDTH = $clog2(FIFO_DEPTH);

    //=========================================================================
    // Internal Signals
    //=========================================================================
    logic [DATA_WIDTH-1:0]  mem [0:FIFO_DEPTH-1];   // FIFO memory array

    logic [ADDR_WIDTH-1:0]  wr_ptr;                  // Write pointer
    logic [ADDR_WIDTH-1:0]  rd_ptr;                  // Read pointer
    logic [ADDR_WIDTH:0]    fifo_count;              // Entry count (extra bit for full)

    logic                   wr_valid;                // Actual write occurs
    logic                   rd_valid;                // Actual read occurs

    //=========================================================================
    // Write / Read Validity
    //=========================================================================
    assign wr_valid = wr_en && !full;
    assign rd_valid = rd_en && !empty;

    //=========================================================================
    // FIFO Memory - Write Logic
    //=========================================================================
    always_ff @(posedge clk) begin
        if (wr_valid) begin
            mem[wr_ptr] <= wr_data;
        end
    end

    //=========================================================================
    // FIFO Memory - Read Logic (combinational read)
    //=========================================================================
    assign rd_data = mem[rd_ptr];

    //=========================================================================
    // Write Pointer
    //=========================================================================
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            wr_ptr <= '0;
        end else if (wr_valid) begin
            wr_ptr <= wr_ptr + 1'b1;  // Wraps naturally for power-of-2 depth
        end
    end

    //=========================================================================
    // Read Pointer
    //=========================================================================
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            rd_ptr <= '0;
        end else if (rd_valid) begin
            rd_ptr <= rd_ptr + 1'b1;
        end
    end

    //=========================================================================
    // FIFO Count (occupancy tracker)
    //=========================================================================
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            fifo_count <= '0;
        end else begin
            case ({wr_valid, rd_valid})
                2'b10:   fifo_count <= fifo_count + 1'b1;  // Write only
                2'b01:   fifo_count <= fifo_count - 1'b1;  // Read only
                default: fifo_count <= fifo_count;          // Both or neither
            endcase
        end
    end

    //=========================================================================
    // Status Flags
    //=========================================================================
    assign full         = (fifo_count == FIFO_DEPTH);
    assign empty        = (fifo_count == 0);
    assign almost_full  = (fifo_count >= ALMOST_FULL_THRESHOLD);
    assign almost_empty = (fifo_count <= ALMOST_EMPTY_THRESHOLD) && !empty;
    assign count        = fifo_count;

    //=========================================================================
    // Error Flags (active for one clock cycle)
    //=========================================================================
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            overflow  <= 1'b0;
            underflow <= 1'b0;
        end else begin
            overflow  <= wr_en && full;
            underflow <= rd_en && empty;
        end
    end

    //=========================================================================
    // Assertions (for simulation / formal verification)
    //=========================================================================
    // synthesis translate_off

    // FIFO count should never exceed depth
    always_ff @(posedge clk) begin
        if (rst_n) begin
            assert (fifo_count <= FIFO_DEPTH)
                else $error("[SYNC_FIFO] Count exceeded FIFO depth! count=%0d, depth=%0d",
                            fifo_count, FIFO_DEPTH);
        end
    end

    // Write and read pointers should always be within range
    always_ff @(posedge clk) begin
        if (rst_n) begin
            assert (wr_ptr < FIFO_DEPTH)
                else $error("[SYNC_FIFO] Write pointer out of range: %0d", wr_ptr);
            assert (rd_ptr < FIFO_DEPTH)
                else $error("[SYNC_FIFO] Read pointer out of range: %0d", rd_ptr);
        end
    end

    // synthesis translate_on

endmodule
