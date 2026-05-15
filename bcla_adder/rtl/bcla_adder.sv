//=============================================================================
// Block Carry Lookahead Adder (BCLA) — 16-bit
//
// Architecture:
//   ┌──────────────────────────────────────────────────────────────┐
//   │                    16-bit BCLA Top                           │
//   │                                                              │
//   │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
//   │  │ CLA 4-bit│ │ CLA 4-bit│ │ CLA 4-bit│ │ CLA 4-bit│       │
//   │  │ Block 0  │ │ Block 1  │ │ Block 2  │ │ Block 3  │       │
//   │  │ [3:0]    │ │ [7:4]    │ │ [11:8]   │ │ [15:12]  │       │
//   │  └─┬──┬─────┘ └─┬──┬─────┘ └─┬──┬─────┘ └─┬──┬─────┘       │
//   │    GG GP        GG GP        GG GP        GG GP             │
//   │    │  │          │  │          │  │          │  │             │
//   │  ┌─▼──▼──────────▼──▼──────────▼──▼──────────▼──▼──────────┐ │
//   │  │        Block Carry Lookahead Generator (BCLG)            │ │
//   │  │     Computes block carries C0, C1, C2, C3, Cout          │ │
//   │  └──────────────────────────────────────────────────────────┘ │
//   └──────────────────────────────────────────────────────────────┘
//
// Key Equations (bit-level, within a 4-bit CLA):
//   g[i] = A[i] & B[i]            (bit generate)
//   p[i] = A[i] ^ B[i]            (bit propagate)
//   c[1] = g[0] | (p[0] & cin)
//   c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & cin)
//   c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0]) |
//          (p[2] & p[1] & p[0] & cin)
//
// Group signals:
//   GG = g[3] | (p[3]&g[2]) | (p[3]&p[2]&g[1]) | (p[3]&p[2]&p[1]&g[0])
//   GP = p[3] & p[2] & p[1] & p[0]
//
// Block-level lookahead:
//   C[i+1] = GG[i] | (GP[i] & C[i])   — expanded to remove ripple
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================


//=============================================================================
// Module: cla_4bit
// Description: 4-bit Carry Lookahead Adder block
//   Computes 4-bit sum using parallel carry generation.
//   Outputs group generate (GG) and group propagate (GP) for the
//   block-level lookahead generator.
//=============================================================================
module cla_4bit (
    input  logic [3:0] A,       // 4-bit operand A
    input  logic [3:0] B,       // 4-bit operand B
    input  logic       cin,     // Carry input to this block
    output logic [3:0] S,       // 4-bit sum
    output logic       GG,      // Group generate
    output logic       GP       // Group propagate
);

    // Bit-level generate and propagate
    logic [3:0] g, p;
    assign g = A & B;
    assign p = A ^ B;

    // Carry lookahead — all carries computed in parallel from cin
    logic [3:1] c;
    assign c[1] = g[0] | (p[0] & cin);
    assign c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & cin);
    assign c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0])
                       | (p[2] & p[1] & p[0] & cin);

    // Sum bits
    assign S[0] = p[0] ^ cin;
    assign S[1] = p[1] ^ c[1];
    assign S[2] = p[2] ^ c[2];
    assign S[3] = p[3] ^ c[3];

    // Group generate: carry is generated within this block (independent of cin)
    assign GG = g[3] | (p[3] & g[2]) | (p[3] & p[2] & g[1])
                     | (p[3] & p[2] & p[1] & g[0]);

    // Group propagate: carry propagates through all 4 bits
    assign GP = p[3] & p[2] & p[1] & p[0];

endmodule


//=============================================================================
// Module: bcla_generator
// Description: Block Carry Lookahead Generator
//   Second-level lookahead that computes carry into each 4-bit block
//   using group generate (GG) and group propagate (GP) signals.
//   Handles 4 blocks (16-bit adder).
//=============================================================================
module bcla_generator (
    input  logic [3:0] GG,          // Group generates from 4 CLA blocks
    input  logic [3:0] GP,          // Group propagates from 4 CLA blocks
    input  logic       cin,         // Carry input to the adder
    output logic [3:0] block_cin,   // Carry into each block
    output logic       cout         // Final carry out
);

    // Block carry-in's — all computed in parallel from cin (no ripple!)
    assign block_cin[0] = cin;

    assign block_cin[1] = GG[0]
                        | (GP[0] & cin);

    assign block_cin[2] = GG[1]
                        | (GP[1] & GG[0])
                        | (GP[1] & GP[0] & cin);

    assign block_cin[3] = GG[2]
                        | (GP[2] & GG[1])
                        | (GP[2] & GP[1] & GG[0])
                        | (GP[2] & GP[1] & GP[0] & cin);

    // Final carry out
    assign cout = GG[3]
                | (GP[3] & GG[2])
                | (GP[3] & GP[2] & GG[1])
                | (GP[3] & GP[2] & GP[1] & GG[0])
                | (GP[3] & GP[2] & GP[1] & GP[0] & cin);

endmodule


//=============================================================================
// Module: bcla_adder
// Description: 16-bit Block Carry Lookahead Adder (Top Module)
//   Combines four 4-bit CLA blocks with a block carry lookahead generator
//   to form a fast 16-bit adder with O(1) carry computation depth.
//=============================================================================
module bcla_adder (
    input  logic [15:0] A,          // 16-bit operand A
    input  logic [15:0] B,          // 16-bit operand B
    input  logic        cin,        // Carry input
    output logic [15:0] S,          // 16-bit sum
    output logic        cout,       // Carry output
    output logic        overflow    // Signed overflow flag
);

    // Group generate and propagate from each 4-bit block
    logic [3:0] GG, GP;

    // Block carry inputs from the BCLG
    logic [3:0] block_cin;

    //=========================================================================
    // Block Carry Lookahead Generator (second-level lookahead)
    //=========================================================================
    bcla_generator u_bclg (
        .GG        (GG),
        .GP        (GP),
        .cin       (cin),
        .block_cin (block_cin),
        .cout      (cout)
    );

    //=========================================================================
    // Four 4-bit CLA Blocks
    //=========================================================================

    // Block 0: bits [3:0]
    cla_4bit u_cla0 (
        .A   (A[3:0]),
        .B   (B[3:0]),
        .cin (block_cin[0]),
        .S   (S[3:0]),
        .GG  (GG[0]),
        .GP  (GP[0])
    );

    // Block 1: bits [7:4]
    cla_4bit u_cla1 (
        .A   (A[7:4]),
        .B   (B[7:4]),
        .cin (block_cin[1]),
        .S   (S[7:4]),
        .GG  (GG[1]),
        .GP  (GP[1])
    );

    // Block 2: bits [11:8]
    cla_4bit u_cla2 (
        .A   (A[11:8]),
        .B   (B[11:8]),
        .cin (block_cin[2]),
        .S   (S[11:8]),
        .GG  (GG[2]),
        .GP  (GP[2])
    );

    // Block 3: bits [15:12]
    cla_4bit u_cla3 (
        .A   (A[15:12]),
        .B   (B[15:12]),
        .cin (block_cin[3]),
        .S   (S[15:12]),
        .GG  (GG[3]),
        .GP  (GP[3])
    );

    //=========================================================================
    // Signed Overflow Detection
    //   Overflow when both inputs have the same sign but the result differs
    //=========================================================================
    assign overflow = (A[15] == B[15]) && (S[15] != A[15]);

endmodule
