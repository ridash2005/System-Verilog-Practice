//=============================================================================
// Module: booths_multiplier
// Description: Radix-2 Booth's Algorithm Multiplier (Sequential)
//
//   Takes two N-bit signed (2's complement) operands and produces
//   a 2N-bit signed product. Uses iterative Booth encoding with
//   arithmetic right shift — completes in N+1 clock cycles after start.
//
// Algorithm (per iteration):
//   Examine {Q[0], Q_{-1}}:
//     00 → no operation
//     01 → A = A + M  (add multiplicand)
//     10 → A = A - M  (subtract multiplicand)
//     11 → no operation
//   Then arithmetic-right-shift {A, Q, Q_{-1}} by 1.
//   Repeat N times.
//
// Parameters:
//   N - Operand width in bits (default: 8)
//
// Interface:
//   start          - Assert for 1 cycle to begin multiplication
//   multiplicand   - N-bit signed input (latched on start)
//   multiplier     - N-bit signed input (latched on start)
//   product        - 2N-bit signed result (valid when done=1)
//   done           - Pulses HIGH for 1 cycle when product is ready
//   busy           - HIGH while computation is in progress
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================

module booths_multiplier #(
    parameter int N = 8
) (
    input  logic              clk,
    input  logic              rst_n,         // Active-low synchronous reset
    input  logic              start,         // Start pulse
    input  logic [N-1:0]      multiplicand,  // Signed operand A
    input  logic [N-1:0]      multiplier,    // Signed operand B
    output logic [2*N-1:0]    product,       // Signed result = A × B
    output logic              done,          // Result valid pulse
    output logic              busy           // Computation in progress
);

    //=========================================================================
    // FSM States
    //=========================================================================
    localparam logic [1:0] S_IDLE    = 2'b00;
    localparam logic [1:0] S_COMPUTE = 2'b01;
    localparam logic [1:0] S_DONE    = 2'b10;

    logic [1:0] state;

    //=========================================================================
    // Booth's Working Registers
    //=========================================================================
    logic signed [N:0]     A;       // Accumulator (N+1 bits for add/sub overflow)
    logic        [N-1:0]   Q;       // Multiplier shift register
    logic                  Q_m1;    // Q_{-1} bit (Booth look-ahead)
    logic signed [N:0]     M;       // Stored multiplicand (sign-extended to N+1)
    logic [$clog2(N):0]    cnt;     // Iteration counter (counts N down to 1)

    //=========================================================================
    // Sign extension of multiplicand (combinational, for latching on start)
    //=========================================================================
    wire signed [N:0] M_ext = $signed({multiplicand[N-1], multiplicand});

    //=========================================================================
    // Booth Encoding — extract the 2-bit code {Q[0], Q_{-1}}
    //=========================================================================
    wire [1:0] booth_code = {Q[0], Q_m1};

    //=========================================================================
    // Combinational: Booth Add / Subtract Decision
    //=========================================================================
    logic signed [N:0] A_next;

    always_comb begin
        case (booth_code)
            2'b01:   A_next = A + M;   // Add multiplicand
            2'b10:   A_next = A - M;   // Subtract multiplicand
            default: A_next = A;       // No operation (00 or 11)
        endcase
    end

    //=========================================================================
    // Arithmetic Right Shift intermediate signals
    //=========================================================================
    wire signed [N:0] A_shifted = {A_next[N], A_next[N:1]};
    wire [N-1:0]      Q_shifted = {A_next[0], Q[N-1:1]};
    wire              Q_m1_next = Q[0];

    //=========================================================================
    // Sequential: FSM + Datapath
    //=========================================================================
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state   <= S_IDLE;
            A       <= '0;
            Q       <= '0;
            Q_m1    <= 1'b0;
            M       <= '0;
            cnt     <= '0;
            product <= '0;
            done    <= 1'b0;
            busy    <= 1'b0;
        end else begin
            case (state)
                // ---------------------------------------------------------
                // IDLE: Wait for start pulse, latch operands
                // ---------------------------------------------------------
                S_IDLE: begin
                    done <= 1'b0;
                    if (start) begin
                        A    <= '0;
                        Q    <= multiplier;
                        Q_m1 <= 1'b0;
                        M    <= M_ext;
                        cnt  <= N;
                        busy <= 1'b1;
                        state <= S_COMPUTE;
                    end
                end

                // ---------------------------------------------------------
                // COMPUTE: One Booth iteration per clock cycle
                //   1. Add/Sub based on {Q[0], Q_{-1}}  (combinational A_next)
                //   2. Arithmetic right shift {A_next, Q, Q_m1}
                //   3. Decrement counter
                // ---------------------------------------------------------
                S_COMPUTE: begin
                    A    <= A_shifted;
                    Q    <= Q_shifted;
                    Q_m1 <= Q_m1_next;
                    cnt  <= cnt - 1;

                    if (cnt == 1) begin
                        state <= S_DONE;
                    end
                end

                // ---------------------------------------------------------
                // DONE: Capture product and signal completion
                // ---------------------------------------------------------
                S_DONE: begin
                    product <= {A[N-1:0], Q};   // 2N-bit signed result
                    done    <= 1'b1;
                    busy    <= 1'b0;
                    state   <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
