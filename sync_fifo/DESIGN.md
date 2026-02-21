# Synchronous FIFO — Design Documentation

## 1. High-Level Architecture

```
                    ┌─────────────────────────────────────┐
                    │         SYNCHRONOUS FIFO             │
                    │                                     │
    wr_en ─────────▶│  ┌───────────────────────────────┐  │
    wr_data[7:0] ──▶│  │   Memory Array (16 × 8-bit)   │  │──▶ rd_data[7:0]
                    │  │   mem[0] ... mem[15]           │  │
    rd_en ─────────▶│  └───────┬───────────┬───────────┘  │
                    │          │           │               │
    clk ───────────▶│    ┌─────▼─┐   ┌─────▼─┐            │
    rst_n ─────────▶│    │wr_ptr │   │rd_ptr │            │
                    │    └───┬───┘   └───┬───┘            │
                    │        │           │                 │
                    │    ┌───▼───────────▼───┐             │
                    │    │   Count Logic     │             │──▶ count[4:0]
                    │    │   (fifo_count)    │             │
                    │    └───────┬───────────┘             │
                    │            │                         │
                    │    ┌───────▼───────────┐             │
                    │    │   Flag Generation │             │──▶ full, empty
                    │    │                   │             │──▶ almost_full
                    │    │                   │             │──▶ almost_empty
                    │    │                   │             │──▶ overflow
                    │    │                   │             │──▶ underflow
                    │    └───────────────────┘             │
                    └─────────────────────────────────────┘
```

## 2. Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| `DATA_WIDTH` | 8 | Width of each data word (bits) |
| `FIFO_DEPTH` | 16 | Number of entries (must be power of 2) |
| `ALMOST_FULL_THRESHOLD` | 14 | Count ≥ this → `almost_full` asserts |
| `ALMOST_EMPTY_THRESHOLD` | 2 | 0 < count ≤ this → `almost_empty` asserts |

## 3. Signal Description

### Inputs

| Signal | Width | Description |
|--------|-------|-------------|
| `clk` | 1 | System clock |
| `rst_n` | 1 | Active-low synchronous reset |
| `wr_en` | 1 | Write enable — write `wr_data` into FIFO |
| `wr_data` | DATA_WIDTH | Data to write |
| `rd_en` | 1 | Read enable — advance read pointer |

### Outputs

| Signal | Width | Description |
|--------|-------|-------------|
| `rd_data` | DATA_WIDTH | Combinational read: `mem[rd_ptr]` |
| `full` | 1 | HIGH when `count == FIFO_DEPTH` |
| `empty` | 1 | HIGH when `count == 0` |
| `almost_full` | 1 | HIGH when `count >= ALMOST_FULL_THRESHOLD` |
| `almost_empty` | 1 | HIGH when `0 < count <= ALMOST_EMPTY_THRESHOLD` |
| `overflow` | 1 | Registered — HIGH for 1 cycle if `wr_en && full` |
| `underflow` | 1 | Registered — HIGH for 1 cycle if `rd_en && empty` |
| `count` | $clog2(DEPTH)+1 | Current number of valid entries |

## 4. Write Flow

```
                    ┌───────────────┐
                    │   wr_en = 1?  │
                    └───────┬───────┘
                            │
                   ┌────────▼────────┐
                   │   full == 1?    │
                   └───┬─────────┬───┘
                       │ YES     │ NO
                       │         │
              ┌────────▼──┐  ┌───▼──────────────────┐
              │ overflow   │  │ WRITE VALID           │
              │ flag set   │  │                       │
              │ next cycle │  │ mem[wr_ptr] ← wr_data │
              │            │  │ wr_ptr ← wr_ptr + 1   │
              │ Data NOT   │  │ fifo_count++           │
              │ written    │  │                       │
              └────────────┘  └───────────────────────┘
```

## 5. Read Flow

```
                    ┌───────────────┐
                    │   rd_en = 1?  │
                    └───────┬───────┘
                            │
                   ┌────────▼────────┐
                   │  empty == 1?    │
                   └───┬─────────┬───┘
                       │ YES     │ NO
                       │         │
              ┌────────▼──┐  ┌───▼──────────────────┐
              │ underflow  │  │ READ VALID            │
              │ flag set   │  │                       │
              │ next cycle │  │ rd_data = mem[rd_ptr]  │
              │            │  │ (combinational)       │
              │ No pointer │  │ rd_ptr ← rd_ptr + 1   │
              │ advance    │  │ fifo_count--           │
              └────────────┘  └───────────────────────┘
```

## 6. Simultaneous Read + Write

```
    ┌─────────────────────────────────────────────────────┐
    │  {wr_valid, rd_valid}                               │
    │                                                     │
    │  2'b10 (Write only):   fifo_count ← count + 1      │
    │  2'b01 (Read only):    fifo_count ← count - 1      │
    │  2'b11 (Both):         fifo_count ← count (stable)  │
    │  2'b00 (Neither):      fifo_count ← count (stable)  │
    └─────────────────────────────────────────────────────┘
```

## 7. Pointer Wrap-Around

```
    Memory:   [ 0 ][ 1 ][ 2 ][ 3 ]...[ 14 ][ 15 ]
                                               │
                                               ▼
    wr_ptr is 4-bit [3:0] → wraps 15 → 0 naturally
    rd_ptr is 4-bit [3:0] → wraps 15 → 0 naturally

    Example (DEPTH=16, 4-bit pointers):
      wr_ptr = 4'b1111 (15)
      wr_ptr + 1 = 4'b0000 (0)  ← automatic wrap
```

## 8. Flag Truth Table

| Condition | `empty` | `full` | `almost_empty` | `almost_full` |
|-----------|---------|--------|----------------|---------------|
| count = 0 | **1** | 0 | 0 | 0 |
| count = 1 | 0 | 0 | **1** | 0 |
| count = 2 | 0 | 0 | **1** | 0 |
| count = 3..13 | 0 | 0 | 0 | 0 |
| count = 14 | 0 | 0 | 0 | **1** |
| count = 15 | 0 | 0 | 0 | **1** |
| count = 16 | 0 | **1** | 0 | **1** |

## 9. Timing Diagram (Write then Read)

```
    clk     : ──┐  ┌──┐  ┌──┐  ┌──┐  ┌──┐  ┌──┐  ┌──
                └──┘  └──┘  └──┘  └──┘  └──┘  └──┘

    wr_en   : ────┐        ┌─────────────────
                  └────────┘
    wr_data : ──── 0xA5 ─────────────────────

    rd_en   : ────────────────────┐        ┌─
                                  └────────┘
    rd_data : ────────────── 0xA5 ──────────  (combinational from mem[rd_ptr])

    count   : ─ 0 ──── 1 ──────── 0 ────────

    empty   : ─ 1 ──── 0 ──────── 1 ────────
```

## 10. Key Design Decisions

1. **Combinational read output** (`rd_data = mem[rd_ptr]`) — zero-latency reads, data valid same cycle as `rd_en`
2. **Counter-based tracking** instead of pointer comparison — simpler full/empty logic, supports simultaneous R/W
3. **Power-of-2 depth** — pointers wrap naturally without modulo logic
4. **Registered overflow/underflow** — error flags are pulsed for exactly 1 clock cycle after the offending operation
