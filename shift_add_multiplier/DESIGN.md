# Signed Shift-and-Add Multiplier — Design Documentation

## 1. High-Level Architecture

```
                 ┌──────────────────────────────────────────┐
                 │    SIGNED SHIFT-AND-ADD MULTIPLIER       │
                 │                                          │
   start ───────▶│   ┌──────────────────────────────────┐   │
   multiplicand ▶│   │          FSM Controller           │   │──▶ done
   multiplier ──▶│   │   IDLE ──▶ COMPUTE ──▶ DONE       │   │──▶ busy
                 │   └──────────┬───────────────────────┘   │
                 │              │                            │
                 │   ┌──────────▼───────────────────────┐   │
                 │   │        Datapath                   │   │
                 │   │                                   │   │
                 │   │  ┌─────┐  ┌───┐  ┌─────┐         │   │
                 │   │  │  A  │  │ Q │  │  M  │         │   │
                 │   │  │N+1b │  │Nb │  │N+1b │         │   │
                 │   │  └──┬──┘  └─┬─┘  └─────┘         │   │
                 │   │     │       │                     │   │
                 │   │  ┌──▼───────▼──────────────┐      │   │
                 │   │  │  Shift-and-Add Logic    │      │   │
                 │   │  │  Q[0]=1 & data bit → ADD│      │   │
                 │   │  │  Q[0]=1 & sign bit → SUB│      │   │
                 │   │  │  Q[0]=0 → NOP           │      │   │
                 │   │  └──────────┬──────────────┘      │   │
                 │   │             │                      │   │
                 │   │  ┌──────────▼──────────┐          │   │
                 │   │  │ Arithmetic Right    │          │   │
                 │   │  │ Shift {A, Q}        │          │   │
                 │   │  └─────────────────────┘          │   │
                 │   └───────────────────────────────────┘   │
                 │                                          │
                 │   product = {A[N-1:0], Q}                │──▶ product[2N-1:0]
                 └──────────────────────────────────────────┘
```

## 2. Key Difference from Booth's Multiplier

```
    ┌─────────────────────────────────────────────────────────────────┐
    │                                                                 │
    │  BOOTH'S MULTIPLIER          SHIFT-AND-ADD MULTIPLIER           │
    │  ─────────────────          ───────────────────────             │
    │                                                                 │
    │  Examines BIT PAIRS:         Examines SINGLE BITS:             │
    │  {Q[0], Q_{-1}}              Q[0] only                          │
    │                                                                 │
    │  ┌────────┬──────┐           ┌────────┬──────────────────────┐  │
    │  │ Pair   │Action│           │  Q[0]  │ Action               │  │
    │  ├────────┼──────┤           ├────────┼──────────────────────┤  │
    │  │  00    │ NOP  │           │   0    │ NOP                  │  │
    │  │  01    │ ADD  │           │   1    │ ADD  (if data bit)   │  │
    │  │  10    │ SUB  │           │   1    │ SUB  (if SIGN bit)   │  │
    │  │  11    │ NOP  │           └────────┴──────────────────────┘  │
    │  └────────┴──────┘                                              │
    │                                                                 │
    │  Sign handling:              Sign handling:                     │
    │  IMPLICIT                    EXPLICIT                           │
    │  (pair encoding              (MSB treated specially)            │
    │   handles sign)                                                 │
    └─────────────────────────────────────────────────────────────────┘
```

## 3. The Core Idea: Why Subtract for the Sign Bit?

```
    In 2's complement, an N-bit signed number's value is:

        value = −b[N−1] · 2^(N−1)  +  Σ b[i] · 2^i   (for i = 0 to N−2)
                 ▲                      ▲
                 │                      │
            NEGATIVE weight        POSITIVE weights
            (the sign bit)         (the data bits)

    Example (N=4):
        1110₂ = −1·2³ + 1·2² + 1·2¹ + 0·2⁰
              = −8    + 4    + 2    + 0
              = −2   ✓

    So when multiplying:
    • Data bits (0 to N−2) with value 1 → ADD multiplicand × 2^i
    • Sign bit (N−1) with value 1     → SUBTRACT multiplicand × 2^(N−1)

    The shift-and-add naturally positions the multiplicand at
    the correct power of 2 through the arithmetic right shifts.
```

## 4. FSM State Diagram

```
              start=1
    ┌──────┐ ──────────▶ ┌─────────┐
    │ IDLE │              │ COMPUTE │──┐
    │      │ ◀──────────  │         │  │ cnt > 1
    └──────┘   cnt==1     └─────────┘──┘ (loop)
       ▲                      │
       │                      │ cnt==1
       │       ┌──────┐       │
       └────── │ DONE │ ◀─────┘
               └──────┘
                done=1

    (Identical FSM to Booth's — only the datapath logic differs)
```

## 5. Detailed Algorithm Flow

```
    ┌─────────────────────────────────────┐
    │ INITIALIZE                          │
    │   A     ← 0        (N+1 bits)      │
    │   Q     ← multiplier (N bits)      │
    │   M     ← sign_extend(multiplicand)│
    │   cnt   ← N                        │
    └──────────────┬──────────────────────┘
                   │
                   ▼
    ┌──────────────────────────────────────┐
    │ STEP 1: CHECK CURRENT BIT            │
    │                                      │
    │   Is Q[0] == 1?                      │
    │   ├── NO  → A_next = A (pass thru)  │
    │   └── YES → Is this the sign bit?   │
    │             (cnt == 1?)              │
    │             ├── NO  → A_next = A + M │ ← positive weight
    │             └── YES → A_next = A − M │ ← negative weight
    └──────────────┬───────────────────────┘
                   │
                   ▼
    ┌──────────────────────────────────────┐
    │ STEP 2: ARITHMETIC RIGHT SHIFT       │
    │                                      │
    │   A  ← {A_next[N], A_next[N:1]}    │  ← sign-preserving
    │   Q  ← {A_next[0], Q[N-1:1]}       │  ← LSB of A into MSB of Q
    │                                      │
    │   (The shift positions the current  │
    │    addition at the correct power    │
    │    of 2 for the next iteration)     │
    └──────────────┬───────────────────────┘
                   │
                   ▼
    ┌──────────────────────────────────────┐
    │ STEP 3: DECREMENT                    │
    │   cnt ← cnt - 1                     │
    │                                      │
    │   cnt == 0? ──YES──▶ DONE            │
    │       │                              │
    │      NO → Go back to STEP 1         │
    └──────────────────────────────────────┘
```

## 6. Iteration-by-Iteration Map

```
    For N=8 multiplier Q = [b7 b6 b5 b4 b3 b2 b1 b0]:

    Iteration │ cnt │ Q[0] contains │ Bit weight      │ Action if Q[0]=1
    ──────────┼─────┼───────────────┼─────────────────┼──────────────────
        1     │  8  │  b0 (LSB)     │ +2⁰  = +1      │  A + M
        2     │  7  │  b1           │ +2¹  = +2      │  A + M
        3     │  6  │  b2           │ +2²  = +4      │  A + M
        4     │  5  │  b3           │ +2³  = +8      │  A + M
        5     │  4  │  b4           │ +2⁴  = +16     │  A + M
        6     │  3  │  b5           │ +2⁵  = +32     │  A + M
        7     │  2  │  b6           │ +2⁶  = +64     │  A + M
        8     │  1  │  b7 (MSB)     │ −2⁷  = −128    │  A − M  ◀── SUBTRACT!
```

## 7. Worked Example: (−3) × (−2) with N=4

```
    Multiplicand = 1101 (−3), M = 11101 (sign-extended to 5 bits)
    Multiplier   = 1110 (−2), Q = 1110

    Initialize: A=00000, Q=1110, cnt=4

    ─── Iteration 1 (cnt=4, data bit 0) ───
    Q[0]=0 → NOP
    ASR: A=00000, Q=0111, cnt=3

    ─── Iteration 2 (cnt=3, data bit 1) ───
    Q[0]=1 → ADD: A = 00000 + 11101 = 11101
    ASR: A=11110, Q=1011, cnt=2

    ─── Iteration 3 (cnt=2, data bit 2) ───
    Q[0]=1 → ADD: A = 11110 + 11101 = 11011
    ASR: A=11101, Q=1101, cnt=1

    ─── Iteration 4 (cnt=1, SIGN BIT!) ───
    Q[0]=1 → SUBTRACT: A = 11101 − 11101 = 00000
    ASR: A=00000, Q=0110, cnt=0

    Result: {A[3:0], Q} = {0000, 0110} = 00000110 = +6
    Verify: (−3) × (−2) = +6  ✓
```

## 8. Timing

```
    Latency: N + 1 clock cycles (same as Booth's)

    For N=8:  9 cycles from start to done
    For N=16: 17 cycles from start to done
    For N=32: 33 cycles from start to done
```
