# Booth's Radix-2 Multiplier — Design Documentation

## 1. High-Level Architecture

```
                 ┌──────────────────────────────────────────┐
                 │       BOOTH'S RADIX-2 MULTIPLIER         │
                 │                                          │
   start ───────▶│   ┌──────────────────────────────────┐   │
   multiplicand ▶│   │          FSM Controller           │   │──▶ done
   multiplier ──▶│   │   IDLE ──▶ COMPUTE ──▶ DONE       │   │──▶ busy
                 │   └──────────┬───────────────────────┘   │
                 │              │                            │
                 │   ┌──────────▼───────────────────────┐   │
                 │   │        Datapath                   │   │
                 │   │                                   │   │
                 │   │  ┌─────┐  ┌───┐  ┌────┐  ┌─────┐ │   │
                 │   │  │  A  │  │ Q │  │Q_m1│  │  M  │ │   │
                 │   │  │N+1b │  │Nb │  │ 1b │  │N+1b │ │   │
                 │   │  └──┬──┘  └─┬─┘  └──┬─┘  └─────┘ │   │
                 │   │     │       │       │             │   │
                 │   │  ┌──▼───────▼───────▼──┐          │   │
                 │   │  │  Booth Encoder      │          │   │
                 │   │  │  {Q[0], Q_m1}       │          │   │
                 │   │  │  → Add / Sub / NOP  │          │   │
                 │   │  └──────────┬──────────┘          │   │
                 │   │             │                      │   │
                 │   │  ┌──────────▼──────────┐          │   │
                 │   │  │ Arithmetic Right    │          │   │
                 │   │  │ Shift {A, Q, Q_m1}  │          │   │
                 │   │  └─────────────────────┘          │   │
                 │   └───────────────────────────────────┘   │
                 │                                          │
                 │   product = {A[N-1:0], Q}                │──▶ product[2N-1:0]
                 └──────────────────────────────────────────┘
```

## 2. FSM State Diagram

```
              start=1
    ┌──────┐ ──────────▶ ┌─────────┐
    │ IDLE │              │ COMPUTE │──┐
    │      │ ◀──────────  │         │  │  cnt > 1
    └──────┘   cnt==1     └─────────┘──┘  (loop)
       ▲                      │
       │                      │ cnt==1
       │       ┌──────┐       │
       └────── │ DONE │ ◀─────┘
               │      │
               └──────┘
                done=1
```

### State Descriptions

| State | Duration | Actions |
|-------|----------|---------|
| **IDLE** | Until `start` | Clears `done`, waits for `start`. On `start`: latches operands, initializes A=0, Q=multiplier, M=sign_extend(multiplicand), cnt=N |
| **COMPUTE** | N cycles | Each cycle: Booth encode → Add/Sub/NOP → Arithmetic Right Shift → decrement counter |
| **DONE** | 1 cycle | Captures `product = {A[N-1:0], Q}`, asserts `done=1`, returns to IDLE |

## 3. Booth Encoding Table

```
    ┌──────────────┬────────────┬──────────────────────┐
    │ {Q[0], Q_m1} │  Action    │  Meaning             │
    ├──────────────┼────────────┼──────────────────────┤
    │     0   0    │    NOP     │  No change in run    │
    │     0   1    │   A + M    │  End of run of 1s    │
    │     1   0    │   A - M    │  Start of run of 1s  │
    │     1   1    │    NOP     │  Middle of run of 1s │
    └──────────────┴────────────┴──────────────────────┘
```

## 4. Detailed Algorithm Flow

```
    ┌─────────────────────────────────────┐
    │ INITIALIZE                          │
    │   A     ← 0        (N+1 bits)      │
    │   Q     ← multiplier (N bits)      │
    │   Q_m1  ← 0        (1 bit)         │
    │   M     ← sign_extend(multiplicand)│
    │   cnt   ← N                        │
    └──────────────┬──────────────────────┘
                   │
                   ▼
    ┌──────────────────────────────────────┐
    │ STEP 1: BOOTH ENCODE                 │
    │   Examine {Q[0], Q_m1}               │
    │                                      │
    │   01 → A_next = A + M               │
    │   10 → A_next = A - M               │
    │   00 or 11 → A_next = A             │
    └──────────────┬───────────────────────┘
                   │
                   ▼
    ┌──────────────────────────────────────┐
    │ STEP 2: ARITHMETIC RIGHT SHIFT       │
    │                                      │
    │   Before:  [  A_next (N+1)  ][ Q (N) ][Q_m1]
    │                                      │
    │   After:                             │
    │   A    ← {A_next[N], A_next[N:1]}   │  ← sign bit replicated
    │   Q    ← {A_next[0], Q[N-1:1]}     │  ← LSB of A shifts in
    │   Q_m1 ← Q[0]                      │  ← old LSB of Q
    └──────────────┬───────────────────────┘
                   │
                   ▼
    ┌──────────────────────────────────────┐
    │ STEP 3: DECREMENT                    │
    │   cnt ← cnt - 1                     │
    │                                      │
    │   cnt == 0? ──YES──▶ Go to DONE     │
    │       │                              │
    │      NO                              │
    │       │                              │
    │       ▼                              │
    │   Go back to STEP 1                 │
    └──────────────────────────────────────┘
                   │
                   ▼
    ┌──────────────────────────────────────┐
    │ DONE                                 │
    │   product ← {A[N-1:0], Q}           │
    │   (2N-bit signed result)            │
    └──────────────────────────────────────┘
```

## 5. Worked Example: 3 × (−2) with N=4

```
    Multiplicand = 0011 (+3),  M = 00011 (sign-extended to 5 bits)
    Multiplier   = 1110 (−2),  Q = 1110

    Initialize: A=00000, Q=1110, Q_m1=0, cnt=4

    ─── Iteration 1 (cnt=4) ───
    {Q[0], Q_m1} = {0, 0} → NOP
    A_next = 00000
    ASR: A=00000, Q=0111, Q_m1=0, cnt=3

    ─── Iteration 2 (cnt=3) ───
    {Q[0], Q_m1} = {1, 0} → SUBTRACT: A = 00000 - 00011 = 11101
    A_next = 11101
    ASR: A=11110, Q=1011, Q_m1=1, cnt=2

    ─── Iteration 3 (cnt=2) ───
    {Q[0], Q_m1} = {1, 1} → NOP
    A_next = 11110
    ASR: A=11111, Q=0101, Q_m1=1, cnt=1

    ─── Iteration 4 (cnt=1) ───
    {Q[0], Q_m1} = {1, 1} → NOP
    A_next = 11111
    Wait... let me reconsider. At this point Q=0101.
    {Q[0], Q_m1} = {1, 1} → NOP
    ASR: A=11111, Q=1010, Q_m1=1, cnt=0

    Result: {A[3:0], Q} = {1111, 1010} = 11111010
    Interpret as signed 8-bit: −6 ✓  (3 × −2 = −6)
```

## 6. Why Booth's Works (Intuition)

```
    Standard binary:    1110₂ = 8 + 4 + 2     = 14 (unsigned)
    Booth's recoding:   1110₂ → +1 0 0 -1 0   = 16 - 2 = 14

    For signed (-2):
    1110₂ in 2's complement = -2
    Booth's recoding:  the algorithm naturally handles
    the sign bit because examining bit pairs detects
    transitions between runs of 0s and 1s.

    Key insight: Instead of N additions (one per '1' bit),
    Booth's uses at most N/2 add/subtract operations by
    encoding runs of consecutive 1s as: (2^k+1) − (2^k)
```

## 7. Timing Diagram

```
    clk     : ─┐ ┌┐ ┌┐ ┌┐ ┌┐ ┌┐ ┌┐ ┌┐ ┌┐ ┌┐ ┌┐ ┌┐ ┌─
               └─┘└─┘└─┘└─┘└─┘└─┘└─┘└─┘└─┘└─┘└─┘└─┘

    start   : ──┐     ┌──────────────────────────────────
                └─────┘
    busy    : ────────┐                          ┌───────
                      └──────────────────────────┘
    state   : IDLE  │ COMPUTE (8 cycles for N=8)  │DONE│IDLE

    done    : ────────────────────────────────────┐  ┌───
                                                  └──┘
    product : ──────────────────────────────── VALID ────
```

**Latency: N + 1 clock cycles** (N COMPUTE cycles + 1 DONE cycle)
