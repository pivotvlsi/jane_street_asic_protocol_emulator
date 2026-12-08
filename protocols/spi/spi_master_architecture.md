# SPI Master Architecture — All 4 Modes (`v2-sram-10core`)

A single-core SPI master supporting all four SPI clock modes (Mode 0–3), with full-duplex byte transfers. Each mode is a separate microcode program, selectable at SRAM load time. This is the **protocol-side SPI master** for communicating with external SPI peripherals — distinct from the **SPI slave loader** (`src/spi_slave.v`) which is a hardware block for host-to-emulator communication.

---

## Core Allocation

| Core | Role | Program |
|------|------|---------|
| Core N | SPI master (mode-specific) | `spi_master.asm` / `spi_master_mode1.asm` / `spi_master_mode2.asm` / `spi_master_mode3.asm` |

Single-core implementation per transfer. Load the appropriate mode variant at boot.

---

## Pin Mapping

| Pin | Signal | Direction | Function |
|-----|--------|-----------|----------|
| 0 | CS_N | Output | Chip select (active low) |
| 1 | SCK | Output | Serial clock |
| 2 | MOSI | Output | Master Out, Slave In |
| 3 | MISO | Input | Master In, Slave Out |

`PIN_DIR = 0x07` (pins 0-2 output, pin 3 input).

---

## SPI Mode Matrix

| Mode | CPOL | CPHA | SCK Idle | MOSI Setup | MISO Sample | Program |
|------|------|------|----------|------------|-------------|---------|
| 0 | 0 | 0 | LOW | Before leading edge | Leading (rising) edge | `spi_master.asm` |
| 1 | 0 | 1 | LOW | Leading (rising) edge | Trailing (falling) edge | `spi_master_mode1.asm` |
| 2 | 1 | 0 | HIGH | Before leading edge | Leading (falling) edge | `spi_master_mode2.asm` |
| 3 | 1 | 1 | HIGH | Leading (falling) edge | Trailing (rising) edge | `spi_master_mode3.asm` |

---

## Transfer Sequence (All Modes)

1. **Init:** Set `PIN_DIR`, idle SCK to CPOL level, CS_N = 1.
2. **Start transfer:** Read byte from `RX_FIFO` into `R2`, assert `CS_N = 0`, clear `SHARED_0` (RX accumulator).
3. **Bit loop (8 iterations, MSB-first):**
   - **MOSI drive:** Shift `R2` left, carry → `SET1`/`SET0` on Pin 2.
   - **Clock phase 1:** Drive SCK to active level, wait `TIMER_L = 4` ticks.
   - **MISO sample:** Read `PIN_STATE` bit 3 (mask `0x08`), shift into `SHARED_0`.
   - **Clock phase 2:** Return SCK to idle level, wait `TIMER_L = 4` ticks.
4. **End transfer:** Deassert `CS_N = 1`, write `SHARED_0` (received byte) to `TX_FIFO`.

The exact ordering of MOSI setup vs. clock edge and MISO sampling vs. clock edge differs per mode — see the mode matrix above.

### Scratch Register Usage

| Register | Purpose |
|----------|---------|
| `R2` | TX shift register (MSB-first) |
| `R3` | Bit counter (8 → 0) |
| `SHARED_0` | RX shift register (MISO accumulator) |

---

## Timing

- **SCK half-period:** `TIMER_L = 4` ticks (80 ns at 50 MHz).
- **SCK frequency:** ~6.25 MHz.
- **Full 8-bit transfer:** ~64 ticks of clock + overhead ≈ ~100 ticks (2 µs).
- **Adjustable:** Increase `TIMER_L` for slower peripherals.

---

## Full-Duplex Operation

Every transfer is simultaneously TX and RX: while MOSI shifts out the host-supplied byte, MISO is sampled into `SHARED_0` and returned via `TX_FIFO`. The host reads back `TX_FIFO` to get the slave's response byte.
