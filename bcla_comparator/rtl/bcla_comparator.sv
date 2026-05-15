//=============================================================================
// Block Carry Lookahead Comparator — 16-bit
//
// Uses the same hierarchical lookahead structure as a BCLA adder, but
// replaces carry generate/propagate with comparison generate/propagate:
//
//   CLA Adder:                    Lookahead Comparator:
//   ─────────                     ────────────────────
//   g[i] = A[i] & B[i]           g_gt[i] = A[i] & ~B[i]   (bit A > B)
//   p[i] = A[i] ^ B[i]           g_lt[i] = ~A[i] & B[i]   (bit A < B)
//                                 p_eq[i] = A[i] XNOR B[i] (bit A == B)
//
//   Group Generate:               Group Greater:
//   GG = g3|(p3&g2)|...           GG_gt = g_gt3|(p_eq3 & g_gt2)|...
//
//   Group Propagate:              Group Equal:
//   GP = p3 & p2 & p1 & p0       GP_eq = p_eq3 & p_eq2 & p_eq1 & p_eq0
//
// The equations are structurally identical — CLA lookahead applied
// to magnitude comparison.
//
// Architecture:
//   ┌──────────────────────────────────────────────────────────────┐
//   │                 16-bit Lookahead Comparator                  │
//   │                                                              │
//   │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
//   │  │ CMP 4-bit│ │ CMP 4-bit│ │ CMP 4-bit│ │ CMP 4-bit│       │
//   │  │ Block 0  │ │ Block 1  │ │ Block 2  │ │ Block 3  │       │
//   │  │ [3:0]    │ │ [7:4]    │ │ [11:8]   │ │ [15:12]  │       │
//   │  └─┬──┬──┬──┘ └─┬──┬──┬──┘ └─┬──┬──┬──┘ └─┬──┬──┬──┘       │
//   │  GG_gt GG_lt GP_eq  (× 4 blocks)                            │
//   │  ┌──▼──▼──▼────▼──▼──▼────▼──▼──▼────▼──▼──▼──────────────┐ │
//   │  │        Comparison Lookahead Generator                    │ │
//   │  │   Computes: unsigned_gt, unsigned_lt, equal              │ │
//   │  │   + Signed override logic                                │ │
//   │  └──────────────────────────────────────────────────────────┘ │
//   └──────────────────────────────────────────────────────────────┘
//
// Outputs: A_eq_B, A_gt_B, A_lt_B (unsigned)
//          A_gt_B_signed, A_lt_B_signed (signed/2's complement)
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================


//=============================================================================
// Module: cmp_4bit
// Description: 4-bit Comparator Block (analogous to cla_4bit)
//   Computes bit-level comparison and outputs group generate/propagate
//   signals for the block-level lookahead.
//=============================================================================
module cmp_4bit (
    input  logic [3:0] A,        // 4-bit operand A
    input  logic [3:0] B,        // 4-bit operand B
    output logic       GG_gt,    // Group "generate greater" (A > B within this group)
    output logic       GG_lt,    // Group "generate less"    (A < B within this group)
    output logic       GP_eq     // Group "propagate equal"  (A == B, defer to lower group)
);

    // Bit-level comparison signals
    logic [3:0] g_gt;   // Bit generates "greater"
    logic [3:0] g_lt;   // Bit generates "less"
    logic [3:0] p_eq;   // Bit propagates "equal"

    assign g_gt = A & ~B;          // A[i]=1, B[i]=0 → A > B at this bit
    assign g_lt = ~A & B;          // A[i]=0, B[i]=1 → A < B at this bit
    assign p_eq = ~(A ^ B);        // A[i] == B[i] → equal, propagate

    // Group Generate Greater (CLA-style lookahead, MSB has priority)
    // A > B in this group if the most significant differing bit has A=1, B=0
    assign GG_gt = g_gt[3]
                 | (p_eq[3] & g_gt[2])
                 | (p_eq[3] & p_eq[2] & g_gt[1])
                 | (p_eq[3] & p_eq[2] & p_eq[1] & g_gt[0]);

    // Group Generate Less (same structure)
    assign GG_lt = g_lt[3]
                 | (p_eq[3] & g_lt[2])
                 | (p_eq[3] & p_eq[2] & g_lt[1])
                 | (p_eq[3] & p_eq[2] & p_eq[1] & g_lt[0]);

    // Group Propagate Equal (all bits match → defer to lower group)
    assign GP_eq = p_eq[3] & p_eq[2] & p_eq[1] & p_eq[0];

endmodule


//=============================================================================
// Module: cmp_lookahead
// Description: Block Comparison Lookahead Generator (analogous to bcla_generator)
//   Second-level lookahead that computes the final comparison result from
//   the group signals of 4 comparator blocks. Group 3 is MSB.
//=============================================================================
module cmp_lookahead (
    input  logic [3:0] GG_gt,    // Group "greater" from 4 blocks (MSB = [3])
    input  logic [3:0] GG_lt,    // Group "less" from 4 blocks
    input  logic [3:0] GP_eq,    // Group "equal" from 4 blocks
    output logic       A_gt_B,   // Final: A > B (unsigned)
    output logic       A_lt_B,   // Final: A < B (unsigned)
    output logic       A_eq_B    // Final: A == B
);

    // Unsigned A > B: MSB group (3) has highest priority
    // Same structure as CLA block carry computation!
    assign A_gt_B = GG_gt[3]
                  | (GP_eq[3] & GG_gt[2])
                  | (GP_eq[3] & GP_eq[2] & GG_gt[1])
                  | (GP_eq[3] & GP_eq[2] & GP_eq[1] & GG_gt[0]);

    // Unsigned A < B
    assign A_lt_B = GG_lt[3]
                  | (GP_eq[3] & GG_lt[2])
                  | (GP_eq[3] & GP_eq[2] & GG_lt[1])
                  | (GP_eq[3] & GP_eq[2] & GP_eq[1] & GG_lt[0]);

    // Equal: all groups propagate equal
    assign A_eq_B = GP_eq[3] & GP_eq[2] & GP_eq[1] & GP_eq[0];

endmodule


//=============================================================================
// Module: bcla_comparator
// Description: 16-bit Lookahead Comparator (Top Module)
//   Combines four 4-bit comparator blocks with a comparison lookahead
//   generator. Provides both unsigned and signed comparison outputs.
//
//   Signed comparison handles the MSB (sign bit) specially:
//     - Different signs: negative number is always less
//     - Same signs: use unsigned comparison result
//=============================================================================
module bcla_comparator (
    input  logic [15:0] A,              // 16-bit operand A
    input  logic [15:0] B,              // 16-bit operand B

    // Unsigned comparison outputs
    output logic        unsigned_gt,    // A > B  (unsigned)
    output logic        unsigned_lt,    // A < B  (unsigned)
    output logic        unsigned_ge,    // A >= B (unsigned)
    output logic        unsigned_le,    // A <= B (unsigned)
    output logic        equal,          // A == B

    // Signed comparison outputs
    output logic        signed_gt,      // A > B  (signed, 2's complement)
    output logic        signed_lt,      // A < B  (signed, 2's complement)
    output logic        signed_ge,      // A >= B (signed)
    output logic        signed_le       // A <= B (signed)
);

    //=========================================================================
    // Group signals from each 4-bit comparator block
    //=========================================================================
    logic [3:0] GG_gt, GG_lt, GP_eq;

    //=========================================================================
    // Four 4-bit Comparator Blocks
    //=========================================================================

    // Block 0: bits [3:0]  (LSB)
    cmp_4bit u_cmp0 (
        .A     (A[3:0]),
        .B     (B[3:0]),
        .GG_gt (GG_gt[0]),
        .GG_lt (GG_lt[0]),
        .GP_eq (GP_eq[0])
    );

    // Block 1: bits [7:4]
    cmp_4bit u_cmp1 (
        .A     (A[7:4]),
        .B     (B[7:4]),
        .GG_gt (GG_gt[1]),
        .GG_lt (GG_lt[1]),
        .GP_eq (GP_eq[1])
    );

    // Block 2: bits [11:8]
    cmp_4bit u_cmp2 (
        .A     (A[11:8]),
        .B     (B[11:8]),
        .GG_gt (GG_gt[2]),
        .GG_lt (GG_lt[2]),
        .GP_eq (GP_eq[2])
    );

    // Block 3: bits [15:12]  (MSB)
    cmp_4bit u_cmp3 (
        .A     (A[15:12]),
        .B     (B[15:12]),
        .GG_gt (GG_gt[3]),
        .GG_lt (GG_lt[3]),
        .GP_eq (GP_eq[3])
    );

    //=========================================================================
    // Comparison Lookahead Generator (second-level lookahead)
    //=========================================================================
    cmp_lookahead u_cmp_la (
        .GG_gt (GG_gt),
        .GG_lt (GG_lt),
        .GP_eq (GP_eq),
        .A_gt_B(unsigned_gt),
        .A_lt_B(unsigned_lt),
        .A_eq_B(equal)
    );

    //=========================================================================
    // Derived unsigned outputs
    //=========================================================================
    assign unsigned_ge = unsigned_gt | equal;
    assign unsigned_le = unsigned_lt | equal;

    //=========================================================================
    // Signed Comparison Logic
    //
    // In 2's complement, A[15] is the sign bit:
    //   A[15]=0 → positive (or zero)
    //   A[15]=1 → negative
    //
    // Sign override:
    //   A[15]=0, B[15]=1 → A positive, B negative → A > B (signed)
    //   A[15]=1, B[15]=0 → A negative, B positive → A < B (signed)
    //   A[15]==B[15]     → same sign, signed result = unsigned result
    //=========================================================================
    wire signs_differ = A[15] ^ B[15];

    assign signed_gt = signs_differ ? B[15]       : unsigned_gt;
    assign signed_lt = signs_differ ? A[15]       : unsigned_lt;
    assign signed_ge = signed_gt | equal;
    assign signed_le = signed_lt | equal;

endmodule
