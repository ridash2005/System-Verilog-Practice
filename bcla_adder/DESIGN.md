# Block Carry Lookahead Adder (BCLA) — Design Documentation

## 1. The Problem: Ripple Carry Delay

```
    RIPPLE CARRY ADDER (slow):

    A[15] B[15]   A[14] B[14]          A[1]  B[1]    A[0]  B[0]
      │    │        │    │               │    │        │    │
      ▼    ▼        ▼    ▼               ▼    ▼        ▼    ▼
    ┌────────┐    ┌────────┐           ┌────────┐    ┌────────┐
    │  Full  │◀───│  Full  │◀── ... ◀──│  Full  │◀───│  Full  │◀── cin
    │ Adder  │    │ Adder  │           │ Adder  │    │ Adder  │
    └───┬────┘    └───┬────┘           └───┬────┘    └───┬────┘
        │             │                    │             │
       S[15]        S[14]               S[1]           S[0]

    Critical path: cin → c[1] → c[2] → ... → c[15] → cout
    Delay: O(N) gate delays  ← SLOW for large N!
```

## 2. The Solution: Carry Lookahead

```
    KEY INSIGHT: Any carry can be expressed directly in terms of
    the inputs (A, B) and cin, WITHOUT waiting for previous carries.

    Define for each bit position i:
      g[i] = A[i] & B[i]      ← "generate": produces carry regardless of cin
      p[i] = A[i] ^ B[i]      ← "propagate": passes incoming carry through

    Then ALL carries can be computed in PARALLEL:
      c[1] = g[0] | (p[0] & cin)
      c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & cin)
      c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0]) | (p[2] & p[1] & p[0] & cin)

    Delay: O(1) — all carries available after just 2-3 gate levels!
    But: equations become very wide for large N (fan-in problem)
```

## 3. BCLA Solution: Two-Level Hierarchy

```
    BLOCK CARRY LOOKAHEAD ADDER (BCLA):
    Use CLA within 4-bit groups, then CLA AGAIN between groups.

    Level 1: 4-bit CLA blocks (bit-level lookahead)
    Level 2: Block CLA generator (group-level lookahead)

    ┌─────────────────────────────────────────────────────────────┐
    │                     16-bit BCLA Adder                       │
    │                                                             │
    │  A[3:0]  A[7:4]  A[11:8]  A[15:12]                        │
    │  B[3:0]  B[7:4]  B[11:8]  B[15:12]                        │
    │    │       │        │        │                              │
    │    ▼       ▼        ▼        ▼                              │
    │ ┌──────┐┌──────┐┌──────┐┌──────┐    ← Level 1: 4-bit CLA  │
    │ │CLA-0 ││CLA-1 ││CLA-2 ││CLA-3 │      (bit-level)         │
    │ │[3:0] ││[7:4] ││[11:8]││[15:12]│                          │
    │ └┬──┬──┘└┬──┬──┘└┬──┬──┘└┬──┬──┘                          │
    │  │GG│GP  │GG│GP  │GG│GP  │GG│GP   ← Group signals out     │
    │  │  │    │  │    │  │    │  │                              │
    │  ▼  ▼    ▼  ▼    ▼  ▼    ▼  ▼                              │
    │ ┌──────────────────────────────────┐ ← Level 2: Block CLA  │
    │ │     Block Carry Lookahead Gen    │   (group-level)        │
    │ │                                  │                        │
    │ │  cin → C[0]  C[1]  C[2]  C[3]  Cout                     │
    │ └──┬──────┬──────┬──────┬──────┬───┘                       │
    │    │      │      │      │      │                            │
    │    ▼      ▼      ▼      ▼      ▼                            │
    │  S[3:0] S[7:4] S[11:8] S[15:12] cout                      │
    │                                                             │
    │  Delay: O(1) — only ~4 gate levels total!                  │
    └─────────────────────────────────────────────────────────────┘
```

## 4. Level 1: CLA 4-bit Block Equations

```
    For bits [3:0] within a single 4-bit CLA block:

    ┌─────────────────────────────────────────────────────────────┐
    │ BIT-LEVEL GENERATE & PROPAGATE                              │
    │                                                             │
    │   g[i] = A[i] & B[i]         (carry generated at bit i)   │
    │   p[i] = A[i] ^ B[i]         (carry propagated at bit i)  │
    ├─────────────────────────────────────────────────────────────┤
    │ PARALLEL CARRY COMPUTATION (within block)                   │
    │                                                             │
    │   c[1] = g₀ | (p₀ · cin)                                  │
    │   c[2] = g₁ | (p₁ · g₀) | (p₁ · p₀ · cin)               │
    │   c[3] = g₂ | (p₂ · g₁) | (p₂ · p₁ · g₀)               │
    │              | (p₂ · p₁ · p₀ · cin)                       │
    ├─────────────────────────────────────────────────────────────┤
    │ SUM BITS                                                    │
    │                                                             │
    │   S[0] = p[0] ^ cin                                        │
    │   S[1] = p[1] ^ c[1]                                      │
    │   S[2] = p[2] ^ c[2]                                      │
    │   S[3] = p[3] ^ c[3]                                      │
    ├─────────────────────────────────────────────────────────────┤
    │ GROUP SIGNALS (output to Level 2)                           │
    │                                                             │
    │   GG = g₃ | (p₃·g₂) | (p₃·p₂·g₁) | (p₃·p₂·p₁·g₀)      │
    │        ↑ "Group Generate": block produces carry             │
    │          independently of cin                               │
    │                                                             │
    │   GP = p₃ · p₂ · p₁ · p₀                                  │
    │        ↑ "Group Propagate": block passes cin through        │
    │          all 4 bits                                         │
    └─────────────────────────────────────────────────────────────┘
```

## 5. Level 2: Block Carry Lookahead Generator

```
    Using GG[i] and GP[i] from each 4-bit block:

    ┌─────────────────────────────────────────────────────────────┐
    │ BLOCK CARRY COMPUTATION (identical structure to Level 1!)   │
    │                                                             │
    │   C[0] = cin                                                │
    │                                                             │
    │   C[1] = GG₀ | (GP₀ · cin)                                │
    │                                                             │
    │   C[2] = GG₁ | (GP₁ · GG₀) | (GP₁ · GP₀ · cin)          │
    │                                                             │
    │   C[3] = GG₂ | (GP₂ · GG₁) | (GP₂ · GP₁ · GG₀)         │
    │              | (GP₂ · GP₁ · GP₀ · cin)                    │
    │                                                             │
    │   Cout = GG₃ | (GP₃ · GG₂) | (GP₃ · GP₂ · GG₁)         │
    │              | (GP₃ · GP₂ · GP₁ · GG₀)                   │
    │              | (GP₃ · GP₂ · GP₁ · GP₀ · cin)             │
    └─────────────────────────────────────────────────────────────┘

    Notice: SAME EQUATIONS as Level 1, just replace:
      g[i] → GG[i]     (bit generate → group generate)
      p[i] → GP[i]     (bit propagate → group propagate)
      cin  → cin        (same)
```

## 6. Signal Flow Diagram

```
    A[3:0], B[3:0]    A[7:4], B[7:4]    A[11:8], B[11:8]  A[15:12], B[15:12]
         │                  │                  │                  │
         ▼                  ▼                  ▼                  ▼
    ┌─────────┐       ┌─────────┐       ┌─────────┐       ┌─────────┐
    │ g,p bit │       │ g,p bit │       │ g,p bit │       │ g,p bit │
    │ compute │       │ compute │       │ compute │       │ compute │
    └────┬────┘       └────┬────┘       └────┬────┘       └────┬────┘
         │  Gate Delay 1   │                  │                  │
         ▼                  ▼                  ▼                  ▼
    ┌─────────┐       ┌─────────┐       ┌─────────┐       ┌─────────┐
    │ GG, GP  │       │ GG, GP  │       │ GG, GP  │       │ GG, GP  │
    │ compute │       │ compute │       │ compute │       │ compute │
    └────┬────┘       └────┬────┘       └────┬────┘       └────┬────┘
         │  Gate Delay 2   │                  │                  │
         └────────┬────────┴────────┬─────────┴────────┬────────┘
                  ▼                                    ▼
         ┌─────────────────────────────────────────────────┐
         │       Block Carry Lookahead Generator            │
         │    C[0], C[1], C[2], C[3], Cout                 │
         └──────┬──────┬──────┬──────┬──────┬──────────────┘
                │      │      │      │      │  Gate Delay 3
                ▼      ▼      ▼      ▼      ▼
         ┌──────────────────────────────────────┐
         │   Sum computation (p[i] ^ c[i])      │
         └──────────────────────────────────────┘  Gate Delay 4
                        │
                        ▼
                S[15:0], cout ready!

    Total: ~4 gate delays (vs 16 for ripple carry!)
```

## 7. Overflow Detection

```
    Signed overflow occurs when:
    • Two positive numbers produce a negative result, OR
    • Two negative numbers produce a positive result

    overflow = (A[15] == B[15]) && (S[15] != A[15])

    ┌──────────┬──────────┬──────────┬──────────┐
    │  A[15]   │  B[15]   │  S[15]   │ Overflow │
    ├──────────┼──────────┼──────────┼──────────┤
    │    0     │    0     │    0     │    NO    │  pos + pos = pos ✓
    │    0     │    0     │    1     │   YES    │  pos + pos = neg ✗
    │    0     │    1     │    X     │    NO    │  mixed signs never overflow
    │    1     │    0     │    X     │    NO    │  mixed signs never overflow
    │    1     │    1     │    1     │    NO    │  neg + neg = neg ✓
    │    1     │    1     │    0     │   YES    │  neg + neg = pos ✗
    └──────────┴──────────┴──────────┴──────────┘
```

## 8. Worked Example: 0x0FFF + 0x0001 (carry across block boundary)

```
    A = 0x0FFF = 0000 1111 1111 1111
    B = 0x0001 = 0000 0000 0000 0001
    cin = 0

    Block 0 (bits [3:0]):  A=1111, B=0001
      g = 0001, p = 1110
      GG₀ = 1 (since g[0]=1 generates carry that propagates through p[3:1])
      GP₀ = 0
      C[0] = 0, internal carries all = 1
      S[3:0] = 0000

    Block 1 (bits [7:4]):  A=1111, B=0000
      g = 0000, p = 1111
      GG₁ = 0
      GP₁ = 1  (all bits propagate)
      Needs C[1] from BCLG

    Block 2 (bits [11:8]):  A=1111, B=0000
      GG₂ = 0, GP₂ = 1

    Block 3 (bits [15:12]): A=0000, B=0000
      GG₃ = 0, GP₃ = 0

    BCLG computes:
      C[1] = GG₀ | (GP₀ · cin) = 1 | 0 = 1
      C[2] = GG₁ | (GP₁ · GG₀) = 0 | (1 · 1) = 1
      C[3] = GG₂ | (GP₂ · GG₁) | (GP₂ · GP₁ · GG₀) = 0 | 0 | (1·1·1) = 1
      Cout = 0

    Sums with block carries:
      S[3:0]   = 0000  (with C[0]=0 → carry generated internally)
      S[7:4]   = 0000  (with C[1]=1 → all bits flip from F→0, carry out)
      S[11:8]  = 0000  (with C[2]=1 → same)
      S[15:12] = 0001  (with C[3]=1 → 0+0+1=1)

    Result: S = 0001 0000 0000 0000 = 0x1000  ✓
    (0x0FFF + 0x0001 = 0x1000)
```
