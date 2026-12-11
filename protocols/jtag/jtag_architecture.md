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
1. **Command byte** — comments describe `[7:4]` = command type (`0x1` = Shift-IR, `0x2` = Shift-DR) and `[3:0]` = bit count, but `jtag_master.asm` pops this byte into `R2` and immediately overwrites `R2` with the data byte, ignoring `[7:4]` and `[3:0]` and hardcoding an 8-bit shift (`R3 = 8`).
2. **Data byte** — 8-bit TDI payload to shift.

For each bit (8-bit fixed loop):
1. **TDI setup:** LSB-first shift of `R2` through carry → `SET0`/`SET1` on Pin 2.
2. **TCK rising edge:** `SET1 0` — target samples TDI and TMS.
3. **TDO capture:** `PIN_STATE` is right-shifted 4 times (`SHR` × 4) to move Pin 3 (TDO) into `Carry`, then `jtag_master.asm` executes `LOAD SHARED_0` and `SHL` (which shifts `0` into `ACC[0]` rather than `Carry`) before `STORE SHARED_0`.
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

- **TCK frequency (shift loop):** `SHIFT_LOOP` runs without `TIMER_L` at ~22–23 instruction cycles/bit (~20+ cycles/bit, ~440–460 ns/bit → ~2.2 MHz TCK at 50 MHz), not ~12.5 MHz. (Only `TAP_RST_LOOP` uses `TIMER_L = 2` per high/low phase plus loop overhead.)
- **TAP reset:** 5 pulses with `TIMER_L = 2` per high/low phase plus loop overhead.
- **Full 8-bit shift:** ~180 cycles (~3.6 µs at 50 MHz) including TDI setup, TDO sampling, and loop overhead.

---

## Host Interaction

The host must send a dummy command byte followed by each 8-bit TDI data byte in `RX_FIFO`. Because `jtag_master.asm` overwrites `R2` with the data byte (ignoring `[7:4]` command and `[3:0]` bit-count) and never drives `TMS` (Pin 1) inside `MAIN_LOOP` (leaving `TMS = 0` from `IDLE_TAP`), autonomous or host-commanded TAP state navigation via TMS is not implemented in `jtag_master.asm`.
