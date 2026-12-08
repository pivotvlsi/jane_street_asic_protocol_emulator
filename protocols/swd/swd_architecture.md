# ARM SWD (Serial Wire Debug) Master Architecture (`v2-sram-10core`)

A single-core ARM Serial Wire Debug master implementing the SWD protocol's request/acknowledge handshake. SWD is the 2-wire alternative to JTAG used by ARM Cortex-M processors, requiring only clock and a bidirectional data line.

---

## Core Allocation

| Core | Role | Program |
|------|------|---------|
| Core N | SWD master | `swd_master.asm` |

Single-core implementation.

---

## Pin Mapping

| Pin | Signal | Direction | Function |
|-----|--------|-----------|----------|
| 0 | SWCLK | Output | Serial Wire Clock |
| 1 | SWDIO | Bidirectional | Serial Wire Data I/O |

`PIN_DIR` toggles between `0x03` (both output, during TX phase) and `0x01` (Pin 0 output only, Pin 1 input, during RX/turnaround phase).

---

## SWD Protocol Phases

Each SWD transaction has three phases, all handled in a single main loop iteration:

### Phase 1 — Request Header TX (8 bits, LSB-first)

1. Host supplies an 8-bit SWD request header via `RX_FIFO`.
2. `PIN_DIR = 3` (SWDIO output).
3. For each of 8 bits: shift `R2` right (LSB into carry), drive SWDIO via `SET0`/`SET1`, pulse SWCLK (rising then falling).

The 8-bit header encodes: Start (1), APnDP, RnW, A[2:3], Parity, Stop (0), Park (1).

### Phase 2 — Turnaround

1. `PIN_DIR = 1` (release SWDIO to input).
2. One SWCLK pulse allows the target to take control of SWDIO.

### Phase 3 — ACK Capture (3 bits, LSB-first)

1. For each of 3 bits: pulse SWCLK rising, sample `PIN_STATE` bit 1 (SWDIO).
2. Sampled bits are shifted into `SHARED_0` using SHR + conditional OR of bit 2 (`LOADIB 4`).
3. The 3-bit ACK is written to `TX_FIFO` for the host.

### ACK Decoding (Host-Side)

| ACK Value | Meaning |
|-----------|---------|
| `0b001` (1) | OK — target ready |
| `0b010` (2) | WAIT — target busy, retry |
| `0b100` (4) | FAULT — protocol error |

---

## Scratch Register Usage

| Register | Purpose |
|----------|---------|
| `R2` | Request header shift register (LSB-first) |
| `R3` | Bit counter (8 for TX, 3 for ACK) |
| `SHARED_0` | ACK capture accumulator |

---

## Timing

- **SWCLK frequency:** ~25 MHz (1 rising + 1 falling edge per ~2 instruction cycles at 50 MHz).
- **Full request-ACK cycle:** 8 (TX) + 1 (turnaround) + 3 (ACK) = 12 SWCLK cycles ≈ ~50 ticks (1 µs).

---

## Limitations

The current implementation handles only the request + ACK phases. The 32-bit data phase (read or write) and data parity are not yet implemented in microcode — the host would need to extend the program or use a second core for the data phase. This is sufficient for target identification (`IDCODE` read) and basic DP register access.
