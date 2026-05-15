//=============================================================================
// Module: shift_add_multiplier
// Description: Signed Shift-and-Add Multiplier (Sequential)
//
//   Multiplies two N-bit signed (2's complement) operands to produce
//   a 2N-bit signed product using the shift-and-add method.
//
//   For signed multiplication, bits 0..N-2 of the multiplier have positive
//   positional weight (+2^i), but bit N-1 (MSB) has negative weight (-2^(N-1)).
//   The algorithm adds the multiplicand for '1' data bits and SUBTRACTS the
//   multiplicand for the sign bit (if it is '1').
//
// Algorithm:
//   Initialize: A = 0, Q = multiplier, M = sign_extend(multiplicand)
//   For i = 0 to N-1:
//     if Q[0] == 1:
//       if i == N-1:  A = A - M   (sign bit has negative weight)
//       else:         A = A + M   (data bits have positive weight)
//     Arithmetic right shift {A, Q} by 1
//   Product = {A, Q}
//
// Latency: N + 1 clock cycles after start
//
// Parameters:
//   N - Operand width in bits (default: 8)
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================

module shift_add_multiplier #(
    parameter int N = 8
) (
    input  logic              clk,
    input  logic              rst_n,         // Active-low synchronous reset
    input  logic              start,         // Start pulse (1 cycle)
    input  logic [N-1:0]      multiplicand,  // N-bit signed operand
    input  logic [N-1:0]      multiplier,    // N-bit signed operand
    output logic [2*N-1:0]    product,       // 2N-bit signed result
    output logic              done,          // Result valid pulse (1 cycle)
    output logic              busy           // HIGH while computing
);

    //=========================================================================
    // FSM States
    //=========================================================================
    localparam logic [1:0] S_IDLE    = 2'b00;
    localparam logic [1:0] S_COMPUTE = 2'b01;
    localparam logic [1:0] S_DONE    = 2'b10;

    logic [1:0] state;

    //=========================================================================
    // Datapath Registers
    //=========================================================================
    logic signed [N:0]     A;       // Accumulator (N+1 bits for overflow headroom)
    logic        [N-1:0]   Q;       // Multiplier shift register
    logic signed [N:0]     M;       // Stored multiplicand (sign-extended to N+1)
    logic [$clog2(N):0]    cnt;     // Iteration counter (N down to 1)

    //=========================================================================
    // Combinational: Sign-extend multiplicand for latching
    //=========================================================================
    wire signed [N:0] M_ext = $signed({multiplicand[N-1], multiplicand});

    //=========================================================================
    // Combinational: Shift-and-Add / Subtract Logic
    //
    //   cnt == 1 → processing the MSB (sign bit) of the multiplier
    //              If Q[0]==1, SUBTRACT M (negative weight)
    //   cnt >  1 → processing a data bit
    //              If Q[0]==1, ADD M (positive weight)
    //   Q[0] == 0 → no operation regardless of position
    //=========================================================================
    wire is_sign_bit = (cnt == 1);

    logic signed [N:0] A_next;

    always_comb begin
        if (Q[0]) begin
            if (is_sign_bit)
                A_next = A - M;     // Sign bit → subtract
            else
                A_next = A + M;     // Data bit → add
        end else begin
            A_next = A;             // Bit is 0 → pass through
        end
    end

    //=========================================================================
    // Combinational: Arithmetic Right Shift of {A_next, Q}
    //=========================================================================
    wire signed [N:0] A_shifted = {A_next[N], A_next[N:1]};   // ASR accumulator
    wire [N-1:0]      Q_shifted = {A_next[0], Q[N-1:1]};      // LSB of A → MSB of Q

    //=========================================================================
    // Sequential: FSM + Datapath
    //=========================================================================
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state   <= S_IDLE;
            A       <= '0;
            Q       <= '0;
            M       <= '0;
            cnt     <= '0;
            product <= '0;
            done    <= 1'b0;
            busy    <= 1'b0;
        end else begin
            case (state)
                // ---------------------------------------------------------
                // IDLE: Wait for start, latch operands
                // ---------------------------------------------------------
                S_IDLE: begin
                    done <= 1'b0;
                    if (start) begin
                        A     <= '0;
                        Q     <= multiplier;
                        M     <= M_ext;
                        cnt   <= N;
                        busy  <= 1'b1;
                        state <= S_COMPUTE;
                    end
                end

                // ---------------------------------------------------------
                // COMPUTE: One shift-and-add iteration per clock cycle
                //   Processes multiplier bits from LSB (cnt=N) to MSB (cnt=1)
                // ---------------------------------------------------------
                S_COMPUTE: begin
                    A   <= A_shifted;
                    Q   <= Q_shifted;
                    cnt <= cnt - 1;

                    if (cnt == 1) begin
                        state <= S_DONE;
                    end
                end

                // ---------------------------------------------------------
                // DONE: Capture result, signal completion
                // ---------------------------------------------------------
                S_DONE: begin
                    product <= {A[N-1:0], Q};
                    done    <= 1'b1;
                    busy    <= 1'b0;
                    state   <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
