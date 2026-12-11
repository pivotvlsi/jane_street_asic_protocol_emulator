# CAN 2.0A/B TX/RX Architecture (`v2-sram-10core`)

CAN bus communication is implemented as a **2-core pipeline** on the 10-core emulator: one core handles TX with bit stuffing, the other handles RX with CRC feeding. Both cores share a single CAN bus pair (Pin 0 = CAN_TX, Pin 1 = CAN_RX) and operate at a configurable bit rate controlled by the hardware `TIMER_L`.

---

## Core Allocation

| Core | Role | Program |
|------|------|---------|
| Core N | TX driver + bit stuffer | `can_cpu0_tx_stuffer.asm` |
| Core N+1 | RX sampler + CRC feeder | `can_cpu1_rx_unstuffer.asm` |

---

## Pin Mapping

| Pin | Signal | Direction | Encoding |
|-----|--------|-----------|----------|
| 0 | CAN_TX | Output | `0` = Dominant, `1` = Recessive (idle) |
| 1 | CAN_RX | Input | `0` = Dominant, `1` = Recessive |

---

## TX Core — Bit Stuffing Driver

The TX core reads payload bytes from `RX_FIFO` (host-supplied), serialises them **MSB-first**, and drives Pin 0 with CAN 2.0 bit stuffing:

1. **SOF:** Drives a dominant `0` for one bit time (10 timer ticks).
2. **Bit loop:** Shifts `R2` left through carry, drives Pin 0 with `SET0`/`SET1`, and tracks consecutive identical bits.
3. **Stuff insertion:** After 5 consecutive identical bits (`SHARED_1 == 5`), an opposite-polarity stuff bit is inserted for one bit time before resuming. The polarity tracker (`SHARED_0`) and consecutive counter (`SHARED_1`) are reset after each stuff bit.
4. **Timing:** Each bit period is `TIMER_L = 10` ticks (200 ns at 50 MHz → 5 Mbps max; adjust for standard CAN rates by increasing the timer value).

### Scratch Register Usage

| Register | Purpose |
|----------|---------|
| `R2` | TX shift register (current byte) |
| `R3` | Bit counter (8 → 0) |
| `SHARED_0` | Last transmitted bit polarity (0 or 1) |
| `SHARED_1` | Consecutive identical bit count |

---

## RX Core — Sampler & CRC Feeder

The RX core monitors Pin 1 for incoming CAN frames:

1. **SOF detection:** Polls `PIN_STATE` bit 1 waiting for a recessive-to-dominant transition (`1 → 0`, idle `1` to dominant `0`).
2. **Bit-centre alignment:** After SOF, `can_cpu1_rx_unstuffer.asm` loads `TIMER_L = 12` (12 timer ticks), whereas the bit-period loops in both TX and RX use `TIMER_L = 10` ticks (not 20 ticks, so 12 ticks is not 60% of the `TIMER_L = 10` bit period).
3. **Sampling:** Reads `PIN_STATE` bit 1, shifts into `R2` MSB-first, 8 bits per byte.
4. **CRC + host output:** Completed bytes are written to both `CRC_DATA` (`0xD`, feeding the hardware CRC accelerator) and `TX_FIFO` (returning to host).

---

## Interaction with Hardware

- **TIMER_L:** Paces bit boundaries for both TX and RX cores.
- **CRC accelerator:** RX core feeds received bytes to `CRC_DATA` for automatic CRC-15 computation.
- **RX_FIFO / TX_FIFO:** Host loads TX payloads into RX_FIFO; RX core returns received bytes via TX_FIFO.
- **No inter-core communication via `SHARED_*`:** TX and RX operate independently on their own pins, though `can_cpu0_tx_stuffer.asm` uses `SHARED_0` and `SHARED_1` locally as scratchpad registers (for last transmitted bit polarity and consecutive identical bit count; because reading a shared register clears its valid bit, the TX loop immediately writes the value back with `STORE`).
