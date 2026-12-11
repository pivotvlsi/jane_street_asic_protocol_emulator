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
- **Bit 0:** State 1 (`TX+` HIGH, `TX-` LOW) for first half, State 2 (`TX+` LOW, `TX-` HIGH) for second half → falling edge on `TX+` (rising edge on `TX-`) at midpoint.
- **Bit 1:** State 2 (`TX+` LOW, `TX-` HIGH) for first half, State 1 (`TX+` HIGH, `TX-` LOW) for second half → rising edge on `TX+` (falling edge on `TX-`) at midpoint.

NOP padding between state writes provides half-bit timing.

### Stage 3 — Differential Drivers (Cores 0 and 1)
Both `eth_cpu0_tx_plus.asm` and `eth_cpu1_tx_minus.asm` read `SHARED_1` (hardware stalls until `shared_valid[1]` is set, and reading `SHARED_1` clears `shared_valid[1]`, so the two cores must read `SHARED_1` on the exact same clock cycle; otherwise the first reader clears `shared_valid[1]` and the second stalls until the next encoder write):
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
Accumulates 8 decoded bits from `SHARED_2` into `R2` (LSB-first, using `SHR` + `ADD` with `0x80`/`0x00`, since the ISA has no `OR` instruction), then writes the completed byte to both `CRC_DATA` and `TX_FIFO`.

---

## Timing

At 50 MHz (20 ns/cycle) with NOP-based half-bit pacing in `eth_cpu2_encoder.asm`, the 4 NOPs per half-bit alone take 80 ns, and including the `LOADI`/`STORE`/`JMP`/loop instructions each half-bit takes 6–13+ cycles (≥120 ns per half-bit, well **below** 10BASE-T's 10 Mbps Manchester requirement of 50 ns per half-bit / 20 MHz symbol rate). For true 10BASE-T compliance, the timer would need to pace half-bit boundaries to 50 ns each.

---

## End-to-End TX/RX & Full-Duplex Evidence

- **Assembly & Simulation:** All 6 Ethernet firmware files (`eth_cpu0_tx_plus.asm`..`eth_cpu5_rx_deserializer.asm`) assemble cleanly under `द्वितीय_संस्करण_संयोजक` in `verif/dasha_kendra_pariksha.py`.
- **Full-Duplex Capability:** Because TX (`eth_cpu0`–`eth_cpu2`) and RX (`eth_cpu3`–`eth_cpu5`) use separate cores, they can run simultaneously on isolated pin clusters (`uio[3:0]` for TX, `uio[7:4]` for RX) without pin contention. Note that full 10 Mbps wire-speed 10BASE-T compliance requires an external differential PHY/comparator and timer-paced 50 ns half-bit loops.
