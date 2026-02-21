# BCLA Comparator — Design Documentation

## 1. Core Insight: CLA Structure Applied to Comparison

```
    The equation structures are IDENTICAL between a CLA adder and
    a lookahead comparator — only the signal meanings change:

    ┌────────────────────────────────────────────────────────────────┐
    │                                                                │
    │   CLA ADDER                      LOOKAHEAD COMPARATOR          │
    │   ─────────                      ────────────────────          │
    │                                                                │
    │   Bit-Level:                     Bit-Level:                    │
    │   g[i] = A[i] & B[i]            g_gt[i] = A[i] & ~B[i]       │
    │   (carry generated)             (A > B at this bit)           │
    │                                                                │
    │   p[i] = A[i] ^ B[i]            g_lt[i] = ~A[i] & B[i]       │
    │   (carry propagated)            (A < B at this bit)           │
    │                                                                │
    │                                  p_eq[i] = ~(A[i] ^ B[i])     │
    │                                  (equal → propagate to lower) │
    │                                                                │
    │   Group Generate:                Group Generate Greater:       │
    │   GG = g₃|(p₃·g₂)|             GG_gt = g_gt₃|(p_eq₃·g_gt₂)| │
    │       (p₃·p₂·g₁)|                     (p_eq₃·p_eq₂·g_gt₁)| │
    │       (p₃·p₂·p₁·g₀)                  (p_eq₃·p_eq₂·p_eq₁   │
    │                                         ·g_gt₀)              │
    │                                                                │
    │   Group Propagate:               Group Propagate Equal:        │
    │   GP = p₃·p₂·p₁·p₀             GP_eq = p_eq₃·p_eq₂          │
    │                                         ·p_eq₁·p_eq₀         │
    │                                                                │
    │   ▲ SAME EQUATION SHAPE! ▲        ▲ SAME EQUATION SHAPE! ▲    │
    └────────────────────────────────────────────────────────────────┘
```

## 2. Architecture

```
    ┌──────────────────────────────────────────────────────────────────┐
    │                   16-bit Lookahead Comparator                    │
    │                                                                  │
    │  A[3:0]   A[7:4]   A[11:8]  A[15:12]                           │
    │  B[3:0]   B[7:4]   B[11:8]  B[15:12]                           │
    │    │        │         │        │                                 │
    │    ▼        ▼         ▼        ▼                                 │
    │ ┌───────┐┌───────┐┌───────┐┌───────┐  ← Level 1: 4-bit blocks  │
    │ │CMP-0  ││CMP-1  ││CMP-2  ││CMP-3  │     (bit-level)           │
    │ │[3:0]  ││[7:4]  ││[11:8] ││[15:12]│     (MSB group)           │
    │ └┬──┬─┬─┘└┬──┬─┬─┘└┬──┬─┬─┘└┬──┬─┬─┘                          │
    │  │  │ │   │  │ │   │  │ │   │  │ │                              │
    │ GG  GG GP GG  GG GP GG  GG GP GG  GG GP                        │
    │ gt  lt eq gt  lt eq gt  lt eq gt  lt eq                          │
    │  │  │ │   │  │ │   │  │ │   │  │ │                              │
    │  ▼  ▼ ▼   ▼  ▼ ▼   ▼  ▼ ▼   ▼  ▼ ▼                            │
    │ ┌────────────────────────────────────────────┐  ← Level 2       │
    │ │        Comparison Lookahead Generator       │    (group-level) │
    │ │                                            │                  │
    │ │  Outputs: unsigned_gt, unsigned_lt, equal  │                  │
    │ └────────┬─────────────┬──────────────┬──────┘                  │
    │          │             │              │                          │
    │          ▼             ▼              ▼                          │
    │  ┌──────────────────────────────────────────┐                   │
    │  │          Signed Override Logic            │                   │
    │  │                                          │                   │
    │  │  signs_differ = A[15] ^ B[15]            │                   │
    │  │                                          │                   │
    │  │  signed_gt = signs_differ ? B[15]        │                   │
    │  │                           : unsigned_gt  │                   │
    │  │  signed_lt = signs_differ ? A[15]        │                   │
    │  │                           : unsigned_lt  │                   │
    │  └──────────┬───────────────┬───────────────┘                   │
    │             │               │                                    │
    │             ▼               ▼                                    │
    │      {signed_gt,lt}   {unsigned_gt,lt,ge,le}  equal             │
    └──────────────────────────────────────────────────────────────────┘
```

## 3. Level 1: 4-bit Comparator Block (cmp_4bit)

```
    For a 4-bit group, bit 3 is MSB (highest significance):

    ┌──────────────────────────────────────────────────────┐
    │ BIT-LEVEL SIGNALS                                    │
    │                                                      │
    │   g_gt[i] = A[i] & ~B[i]     A's bit=1, B's bit=0  │
    │   g_lt[i] = ~A[i] & B[i]     A's bit=0, B's bit=1  │
    │   p_eq[i] = ~(A[i] ^ B[i])   Bits are equal         │
    │                                                      │
    │   For each bit, exactly ONE of these is true:        │
    │     g_gt[i]=1  →  A > B at this bit                  │
    │     g_lt[i]=1  →  A < B at this bit                  │
    │     p_eq[i]=1  →  A == B at this bit (propagate)     │
    └──────────────────────────────────────────────────────┘

    ┌──────────────────────────────────────────────────────┐
    │ GROUP SIGNALS (MSB has priority)                      │
    │                                                      │
    │ GG_gt: "A>B somewhere in this group"                 │
    │   = g_gt₃                        ← MSB differs: A>B │
    │   | (p_eq₃ · g_gt₂)             ← MSB equal, bit2  │
    │   | (p_eq₃ · p_eq₂ · g_gt₁)     ← bits 3,2 equal   │
    │   | (p_eq₃ · p_eq₂ · p_eq₁ · g_gt₀) ← only LSB     │
    │                                                      │
    │ GG_lt: (same structure but for g_lt)                 │
    │                                                      │
    │ GP_eq: "All bits equal — defer to lower group"       │
    │   = p_eq₃ · p_eq₂ · p_eq₁ · p_eq₀                  │
    └──────────────────────────────────────────────────────┘
```

## 4. Level 2: Comparison Lookahead Generator

```
    ┌──────────────────────────────────────────────────────┐
    │ GROUP-LEVEL COMPARISON  (group 3 = MSB, 0 = LSB)     │
    │                                                      │
    │ A > B (unsigned) =                                   │
    │   GG_gt₃                                             │
    │   | (GP_eq₃ · GG_gt₂)                               │
    │   | (GP_eq₃ · GP_eq₂ · GG_gt₁)                      │
    │   | (GP_eq₃ · GP_eq₂ · GP_eq₁ · GG_gt₀)            │
    │                                                      │
    │ A < B (unsigned) =                                   │
    │   GG_lt₃                                             │
    │   | (GP_eq₃ · GG_lt₂)                               │
    │   | (GP_eq₃ · GP_eq₂ · GG_lt₁)                      │
    │   | (GP_eq₃ · GP_eq₂ · GP_eq₁ · GG_lt₀)            │
    │                                                      │
    │ A == B =                                             │
    │   GP_eq₃ · GP_eq₂ · GP_eq₁ · GP_eq₀                │
    │                                                      │
    │ Property: exactly ONE of {gt, lt, eq} is always true │
    └──────────────────────────────────────────────────────┘
```

## 5. Signed Comparison Override

```
    ┌──────────────────────────────────────────────────────┐
    │ SIGNED COMPARISON LOGIC                               │
    │                                                      │
    │ In 2's complement:                                   │
    │   A[15]=0 → A is positive (or zero)                  │
    │   A[15]=1 → A is negative                            │
    │                                                      │
    │ Decision flow:                                       │
    │                                                      │
    │            A[15] ≠ B[15]?                            │
    │           ┌───┤     ├───┐                            │
    │           │  YES    NO  │                             │
    │           ▼             ▼                             │
    │     ┌──────────┐   ┌──────────┐                      │
    │     │ OVERRIDE │   │ PASS     │                      │
    │     │          │   │ THROUGH  │                      │
    │     │ A[15]=0  │   │          │                      │
    │     │ B[15]=1  │   │ signed = │                      │
    │     │ → A > B  │   │ unsigned │                      │
    │     │          │   │          │                      │
    │     │ A[15]=1  │   │ (same    │                      │
    │     │ B[15]=0  │   │  sign,   │                      │
    │     │ → A < B  │   │  unsigned│                      │
    │     │          │   │  order   │                      │
    │     └──────────┘   │  holds)  │                      │
    │                    └──────────┘                      │
    │                                                      │
    │ Implementation:                                      │
    │   signed_gt = signs_differ ? B[15] : unsigned_gt    │
    │   signed_lt = signs_differ ? A[15] : unsigned_lt    │
    │                                                      │
    │ Why B[15]?  If signs differ and B[15]=1,            │
    │   B is negative, A is positive → A > B  ✓           │
    └──────────────────────────────────────────────────────┘
```

## 6. Complete Output Truth Table

```
    ┌──────────────────────────────────────────────────────┐
    │ For any inputs A and B, the outputs satisfy:         │
    │                                                      │
    │  unsigned_gt + unsigned_lt + equal = 1  (always)     │
    │  signed_gt   + signed_lt   + equal = 1  (always)     │
    │                                                      │
    │  unsigned_ge = unsigned_gt | equal                   │
    │  unsigned_le = unsigned_lt | equal                   │
    │  signed_ge   = signed_gt   | equal                   │
    │  signed_le   = signed_lt   | equal                   │
    └──────────────────────────────────────────────────────┘
```

## 7. Worked Example: A = 0x8001 vs B = 0x7FFF

```
    A = 1000 0000 0000 0001  (unsigned: 32769, signed: -32767)
    B = 0111 1111 1111 1111  (unsigned: 32767, signed: +32767)

    Block 0 (bits [3:0]):  A=0001, B=1111
      g_gt = 0000, g_lt = 1110, p_eq = 0001
      GG_gt₀ = 0, GG_lt₀ = 1, GP_eq₀ = 0

    Block 1 (bits [7:4]):  A=0000, B=1111
      g_gt = 0000, g_lt = 1111, p_eq = 0000
      GG_gt₁ = 0, GG_lt₁ = 1, GP_eq₁ = 0

    Block 2 (bits [11:8]):  A=0000, B=1111
      GG_gt₂ = 0, GG_lt₂ = 1, GP_eq₂ = 0

    Block 3 (bits [15:12]): A=1000, B=0111
      g_gt = {1&~0, 0&~1, 0&~1, 0&~1} = {1,0,0,0}
      g_lt = {~1&0, ~0&1, ~0&1, ~0&1} = {0,1,1,1}
      p_eq = {0, 0, 0, 0}
      GG_gt₃ = g_gt[3] = 1  ← MSB of A=1, B=0
      GG_lt₃ = 0
      GP_eq₃ = 0

    Level 2:
      unsigned_gt = GG_gt₃ = 1 (MSB group says A>B)
      unsigned_lt = 0
      equal = 0

    Unsigned result: A > B  (32769 > 32767)  ✓

    Signed override:
      signs_differ = A[15] ^ B[15] = 1 ^ 0 = 1  → YES
      signed_gt = B[15] = 0  → A is NOT greater (A is negative!)
      signed_lt = A[15] = 1  → A IS less (A is negative!)

    Signed result: A < B  (-32767 < +32767)  ✓

    This demonstrates how unsigned and signed give OPPOSITE results
    when the operands have different signs.
```

## 8. Gate Delay Analysis

```
    Level 1 (cmp_4bit):
      g_gt, g_lt, p_eq computation:     1 gate delay
      GG_gt, GG_lt, GP_eq computation:  2 gate delays

    Level 2 (cmp_lookahead):
      A_gt_B, A_lt_B, A_eq_B:           2 gate delays

    Signed override (mux):              1 gate delay

    Total: ~4 gate delays  (vs O(N) for naive comparison)

    ┌──────────────────────────────────────────┐
    │  Method           │  16-bit Gate Delay   │
    │───────────────────┼──────────────────────│
    │  Ripple compare   │      ~16 delays      │
    │  Lookahead (BCLA) │      ~4 delays       │
    │  Speedup          │      ~4x faster      │
    └──────────────────────────────────────────┘
```

## 9. Module Hierarchy

```
    bcla_comparator (top)
    ├── cmp_4bit  u_cmp0    (bits [3:0])
    ├── cmp_4bit  u_cmp1    (bits [7:4])
    ├── cmp_4bit  u_cmp2    (bits [11:8])
    ├── cmp_4bit  u_cmp3    (bits [15:12])
    └── cmp_lookahead u_cmp_la
        └── Signed override logic (inline)
```
