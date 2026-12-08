# 10BASE-T Ethernet TX/RX Architecture (`v2-sram-10core`)

Ethernet 10BASE-T Manchester-encoded communication uses **up to 6 cores** in two independent pipelines: a 4-core TX pipeline and a 2-core RX pipeline. This is the most core-intensive protocol in the emulator, demonstrating the architecture's ability to pipeline complex multi-stage signal processing across multiple CPUs.

---

## Core Allocation

### TX Pipeline (4 cores)

| Core | Role | Program | Input | Output |
|------|------|---------|-------|--------|
| Core 3 | Serializer | `eth_cpu3_serializer.asm` | `RX_FIFO` (host bytes) | `SHARED_0` (bit stream) |
| Core 2 | Manchester encoder | `eth_cpu2_encoder.asm` | `SHARED_0` (bits) | `SHARED_1` (drive states) |
| Core 0 | TX+ push-pull driver | `eth_cpu0_tx_plus.asm` | `SHARED_1` (states) | Pin 0 |
| Core 1 | TX- push-pull driver | `eth_cpu1_tx_minus.asm` | `SHARED_1` (states) | Pin 1 |

### RX Pipeline (2 cores)

| Core | Role | Program | Input | Output |
|------|------|---------|-------|--------|
| Core 4 | RX edge detector | `eth_cpu4_rx_edge.asm` | Pin 2 | `SHARED_2` (decoded bits) |
| Core 5 | RX deserializer + CRC | `eth_cpu5_rx_deserializer.asm` | `SHARED_2` (bits) | `TX_FIFO` + `CRC_DATA` |

An alternative RX pair on Pins 0-1 (`eth_cpu0_rx_edge.asm` / `eth_cpu1_rx_deserializer.asm`) uses `SHARED_0`/`SHARED_1` instead, for configurations where TX and RX don't run simultaneously.

---

## Pin Mapping

| Pin | Signal | Direction | Pipeline |
|-----|--------|-----------|----------|
| 0 | TX+ | Output | TX |
| 1 | TX- | Output | TX |
| 2 | RX+ | Input | RX |

---

## TX Pipeline Detail

### Stage 1 — Serializer (Core 3)
Reads bytes from `RX_FIFO`, shifts **LSB-first**, and pushes individual bits to `SHARED_0`. Hardware stalling on `SHARED_0` provides automatic flow control — the serializer blocks until the encoder consumes each bit.

### Stage 2 — Manchester Encoder (Core 2)
Reads bits from `SHARED_0` and produces two half-bit drive states per data bit on `SHARED_1`:
- **Bit 0:** State 1 (TX+ HIGH) for first half, State 2 (TX+ LOW) for second half → rising edge at midpoint.
- **Bit 1:** State 2 for first half, State 1 for second half → falling edge at midpoint.

NOP padding between state writes provides half-bit timing.

### Stage 3 — Differential Drivers (Cores 0 and 1)
Both cores read `SHARED_1` simultaneously (hardware stalls until valid):
- **Core 0 (TX+):** State 1 → `SET1 0` (HIGH), State 2 → `SET0 0` (LOW).
- **Core 1 (TX-):** State 1 → `SET0 1` (LOW), State 2 → `SET1 1` (HIGH).

This produces the differential Manchester signal: TX+ and TX- are always complementary.

---

## RX Pipeline Detail

### Stage 1 — Edge Detector (Core 4)
Monitors Pin 2, detects transitions by comparing `PIN_STATE` against a saved old state (`R2`). On each edge:
1. Pushes the new level (0 or 1) to `SHARED_2`.
2. Waits 3/4 of a bit time (`SHARED_0`, loaded from `RX_FIFO` at startup) to skip the clock edge, ensuring only data edges are decoded.

### Stage 2 — Deserializer & CRC Feeder (Core 5)
Accumulates 8 decoded bits from `SHARED_2` into `R2` (LSB-first, using SHR + OR-in-MSB), then writes the completed byte to both `CRC_DATA` and `TX_FIFO`.

---

## Timing

At 50 MHz with NOP-based half-bit pacing in the encoder, the achievable bit rate depends on the NOP count per half-bit (currently 4 NOPs ≈ 80 ns per half-bit → ~6.25 MHz symbol rate, well above 10BASE-T's 10 Mbps Manchester requirement of 20 MHz symbol rate). For true 10BASE-T compliance, the timer should pace half-bit boundaries to 50 ns each.
