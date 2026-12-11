# Architecture of `fifo.v`

**`fifo.v`** is a parameterised synchronous FIFO instantiated 20 times inside [`tt_um_protocol_emulator.v`](tt_um_protocol_emulator.v) — two per core (one RX, one TX). Each FIFO provides 8-byte buffering between the SPI host interface and the CPU core's MMIO data path.

---

## 1. Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| `DEPTH` | 8 | Number of 8-bit entries in the circular buffer |

---

## 2. Interface

| Port | Width | Direction | Description |
|------|-------|-----------|-------------|
| `clk` | 1 | in | System clock |
| `rst_n` | 1 | in | Active-low asynchronous reset |
| `wdata` | 8 | in | Write data byte |
| `we` | 1 | in | Write enable (ignored when `full`) |
| `rdata` | 8 | out | Read data (combinational from `mem[rptr]`) |
| `re` | 1 | in | Read enable (ignored when `empty`) |
| `empty` | 1 | out | High when `count == 0` |
| `full` | 1 | out | High when `count == DEPTH` |
| `\नलिका_गणना` | 5 | out | Current entry count (formal verification only, gated by `` `ifdef FORMAL ``) |

---

## 3. Internal Architecture

### Circular buffer with separate read/write pointers

```text
  ┌─────────────────────────┐
  │  mem[0..7]  (8 × 8-bit) │
  │  wptr ─► write slot      │
  │  rptr ─► read slot       │
  │  count = entries used    │
  └─────────────────────────┘
```

- **Storage:** 8-entry register file `mem[0:DEPTH-1]`, addressed by the lower 3 bits of each pointer.
- **Pointers:** 4-bit `wptr` and `rptr` — the extra bit allows full/empty disambiguation without wasting a slot.
- **Counter:** 5-bit `count` tracks occupancy directly (`empty = count == 0`, `full = count == DEPTH`).

### Write path (synchronous, no reset)

Writes are gated by `we && !full`. The memory array has no asynchronous reset — only pointers and count are cleared on `!rst_n`.

### Read path (combinational)

`rdata` is wired directly to `mem[rptr[2:0]]`, providing zero-latency read-out. The CPU core sees the front-of-queue byte on the same cycle it asserts `re`.

### Simultaneous read/write

When both `we && !full` and `re && !empty` are asserted on the same cycle, both pointers advance and `count` stays unchanged (passthrough mode).

---

## 4. Per-Core Allocation

Inside `tt_um_protocol_emulator.v`, the `generate` block instantiates for each core `k` (0–9):

| Instance | Direction | SPI → Core | Core → SPI |
|----------|-----------|------------|------------|
| RX FIFO | Host → Core | SPI slave writes via `rx_fifo_we[k]` | Core reads via MMIO `LOAD 0x5` |
| TX FIFO | Core → Host | Core writes via MMIO `STORE 0x4` | SPI slave reads via `tx_fifo_re[k]` |

`FLAGS[6]` (`dhvaja_panjika[6]` at `LOAD 0x8`) is **not** `tx_full` directly — it exposes the sticky `tx_overrun_k` latch, which is set when the core attempts `STORE 0x4` while `tx_full` is high (stalling via `mem_stall_k`) and cleared when the core reads `FLAGS` (`LOAD 0x8`).

---

## 5. Formal Verification

The formal-only output `\नलिका_गणना` (Sanskrit: "pipe count") exposes the internal `count` register to [`formal/formal_fifo.sv`](../formal/formal_fifo.sv) for property checking: FIFO never overflows, never underflows, and read data matches the oldest written byte.
