# Manchester Encoder & Transmitter Architecture (`v2-sram-10core`)

A single-core Manchester encoder following IEEE 802.3 / 10BASE-T conventions. Produces both single-ended and differential outputs for maximum flexibility in physical-layer interfacing.

---

## Core Allocation

| Core | Role | Program |
|------|------|---------|
| Core N | Manchester TX | `manchester_tx.asm` |

Single-core implementation — no inter-core dependencies.

---

## Pin Mapping

| Pin | Signal | Direction | Function |
|-----|--------|-----------|----------|
| 0 | MAN_TX | Output | Single-ended Manchester output |
| 1 | MAN_N | Output | Complementary (differential) output |

`PIN_DIR = 0x03` (both pins output). Idle state: both pins low.

---

## Manchester Encoding Rules

| Data Bit | First Half | Second Half | Midpoint Transition |
|----------|-----------|-------------|---------------------|
| 0 | LOW (Pin 0=0, Pin 1=1) | HIGH (Pin 0=1, Pin 1=0) | Rising edge |
| 1 | HIGH (Pin 0=1, Pin 1=0) | LOW (Pin 0=0, Pin 1=1) | Falling edge |

Pin 0 and Pin 1 are always complementary, providing a true differential signal.

---

## Operation

1. **Wait for data:** Blocks on `RX_FIFO` until the host supplies a byte.
2. **Serialise MSB-first:** Shifts `R2` left through carry, 8 bits per byte.
3. **Encode each bit:**
   - Drive the first-half levels on Pin 0 and Pin 1.
   - Wait half a bit time (`TIMER_L = 4` ticks, 80 ns at 50 MHz).
   - Drive the second-half levels (complement of first half) — this creates the mid-bit transition.
   - Wait another half bit time.
4. **Return to idle:** After 8 bits, both pins return to low.

### Scratch Register Usage

| Register | Purpose |
|----------|---------|
| `R2` | TX shift register (current byte, MSB-first) |
| `R3` | Bit counter (8 → 0) |

---

## Timing

- **Half-bit period:** `TIMER_L = 4` ticks (80 ns timer wait at 50 MHz) plus ~10 cycles/half-bit of pin-update, timer-setup/poll, and loop instruction overhead (more on the second half-bit due to `NEXT_BIT`/`BIT_LOOP` control flow).
- **Full bit period:** ~280+ ns timer + instruction overhead (~3–3.5 Mbps actual throughput at 50 MHz; 160 ns / 6.25 Mbps would be the timer-only duration without loop overhead).
- **Adjustable:** Increase `TIMER_L` for lower bit rates (e.g., `TIMER_L = 25` adds a 500 ns half-bit timer delay on top of the ~10 cycles/half-bit loop overhead, yielding <1 Mbps). Note that 10BASE-T 10 Mbps Manchester (20 MHz symbol rate, 50 ns half-bits = 2.5 cycles at 50 MHz) cannot be reached by this single-core timer loop because of the ~10 cycles/half-bit instruction overhead.

---

## Comparison with Ethernet TX Pipeline

The standalone Manchester TX (`manchester_tx.asm`) performs encoding and driving in a single core, suitable for simple point-to-point links. The Ethernet TX pipeline (`eth_cpu0..3`) splits the same work across 4 cores for higher throughput and true differential push-pull driving with separate TX+/TX- cores. Use the standalone version when core budget is tight; use the pipeline when maximum performance or Ethernet compliance is needed.
