# JTAG (IEEE 1149.1) Master Architecture (`v2-sram-10core`)

A single-core JTAG Test Access Port (TAP) master that implements the standard 4-wire synchronous debug interface. The core drives TCK, TMS, and TDI while sampling TDO, enabling boundary scan and debug register access on external devices.

---

## Core Allocation

| Core | Role | Program |
|------|------|---------|
| Core N | JTAG TAP master | `jtag_master.asm` |

Single-core implementation — no inter-core shared registers needed.

---

## Pin Mapping

| Pin | Signal | Direction | Function |
|-----|--------|-----------|----------|
| 0 | TCK | Output | Test Clock (idle low) |
| 1 | TMS | Output | Test Mode Select (default high) |
| 2 | TDI | Output | Test Data In (to target DUT) |
| 3 | TDO | Input | Test Data Out (from target DUT) |

`PIN_DIR = 0x07` (pins 0-2 output, pin 3 input).

---

## TAP State Machine Control

### Reset Sequence
5 consecutive TCK pulses with TMS=1 guarantee transition to Test-Logic-Reset from any TAP state. Each pulse has a 2-tick high/low period (40 ns per phase at 50 MHz).

### Idle Transition
One TCK pulse with TMS=0 moves from Test-Logic-Reset → Run-Test/Idle.

---

## Shift Operation

The main loop accepts two bytes from `RX_FIFO`:
1. **Command byte** — `[7:4]` = command type (`0x1` = Shift-IR, `0x2` = Shift-DR), `[3:0]` = bit count.
2. **Data byte** — 8-bit TDI payload to shift.

For each bit (8-bit fixed loop):
1. **TDI setup:** LSB-first shift of `R2` through carry → `SET0`/`SET1` on Pin 2.
2. **TCK rising edge:** `SET1 0` — target samples TDI and TMS.
3. **TDO capture:** `PIN_STATE` is right-shifted 3 times to extract Pin 3 (TDO) into carry, then shifted into `SHARED_0` accumulator.
4. **TCK falling edge:** `SET0 0`.

After 8 bits, the captured TDO byte (`SHARED_0`) is written to `TX_FIFO`.

### Scratch Register Usage

| Register | Purpose |
|----------|---------|
| `R2` | TDI shift register (LSB-first) |
| `R3` | Bit counter (8 → 0) |
| `SHARED_0` | TDO capture accumulator |

---

## Timing

- **TCK frequency:** Approximately 2 ticks per half-cycle (40 ns) → ~12.5 MHz TCK.
- **TAP reset:** 5 × 2 × 2 = 20 ticks (400 ns).
- **Full 8-bit shift:** ~100 ticks (2 µs) including TDI setup and TDO sampling.

---

## Host Interaction

The host sequences TAP state navigation by sending appropriate command bytes. The core handles the low-level shift but does not autonomously navigate between Shift-IR and Shift-DR — TMS transitions for state machine navigation are the host's responsibility via pre-loaded TMS patterns.
