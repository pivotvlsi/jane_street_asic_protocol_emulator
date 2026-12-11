# 10-Core Pipelined SRAM Protocol Emulator ASIC (`v2-sram-10core`)

An entry for the **Jane Street Hardware Challenge / ASIC Protocol Emulator Competition**, developed by **[PivotVLSI](https://pivotvlsi.in/)**, targeting the **IHP 130 nm CMOS5L PDK (`ihp-sg13cmos5l`)** on Tiny Tapeout (`8x4` tile slot, **50 MHz** clock target).

## Project Overview

**A 10-core, SRAM-programmable, concurrent protocol execution engine.**

Instead of fixed-function hardware UART/SPI/I2C blocks, this ASIC integrates **10 independent 2-stage (`IF -> EX`) 8-bit accumulator cores (`Core 0`–`Core 9`)**, each paired with a hard **`256 x 16` IHP SRAM macro (`RM_IHPSG13_1P_256x16_c2_bm_bist`)** dynamically programmed over an **SPI Mode 0** host bus (`0x00..0x09`). Two isolated 4-bit bidirectional I/O clusters (`uio[3:0]` for Cores 0–5, `uio[7:4]` for Cores 6–9), shared inter-core handshake registers (`SHARED_0..3`), per-core 16-bit timers and 8-byte RX/TX FIFOs (`20` total), a **Universal CRC-32 engine** (`sarvatrika_chakriya_punaravritti`), and a **10-core Two-Wire Debugger** (`dvitantri_shodhana`) enable simultaneous multi-protocol software-defined emulation.

### Three Core Demonstrations
1. **Ten cores executing independently:** Each core (`Core 0`–`Core 9`) has its own `256 x 16` instruction SRAM, 16-bit timer, and 8-byte RX/TX FIFOs, executing concurrently at 50 MHz (`verif/tb_10core_simultaneous.v`).
2. **Multiple protocols operating simultaneously:** Isolated 4-bit pin clusters (`uio[3:0]` and `uio[7:4]`) and `SHARED_0..3` pipelines run multiple protocols in parallel without bus contention (`verif/dasha_kendra_pariksha.py`, 10/10 suites).
3. **Protocol switching via firmware without changing hardware:** Reprogramming any core's `256 x 16` SRAM over SPI (`0x00..0x09`) swaps the active protocol on the same silicon without resynthesis.

## Key Features
* **10-Core Pipelined SRAM Cluster:** `10` cores × `256 x 16` SRAM (`5,120 Bytes` of instruction memory), executing 1 instruction/cycle (2 cycles on taken branches).
* **Isolated Dual 4-Bit Protocol Buses (`uio[7:0]`):** Direction-masked OR-multiplexed `uio[3:0]` (Cores 0–5) and `uio[7:4]` (Cores 6–9) allow two independent protocol clusters to execute simultaneously.
* **SPI Host Control & Data Plane (`spi_slave.v`):** `0x00..0x09` (16-bit SRAM load), `0x10..0x19` (`RX_FIFO` push), `0x20..0x29` (`TX_FIFO` pop), `0x60..0x6F` (Universal CRC-32 config).
* **Universal CRC-32 Accelerator (`sarvatrika_chakriya_punaravritti.v`):** Programmable width (`1..32` bits), polynomial, seed, XOR mask, and reflection, shared across cores via `CRC_DATA` (`0xD`) / `CRC_CTRL` (`0xE`).
* **Two-Wire Debug Controller (`dvitantri_shodhana.v`):** Individual halt/resume (`01`), register read (`10`: `ACC`, `B`, `R2`, `R3`, `FLAGS`, `PIN_DIR`, `PIN_OUT`), and `pc_ex` read (`11`) across Cores `0..9` (`ui_in[3]`, `ui_in[2]`, `uo_out[7]`).
* **Hardware FIFOs & Global Interrupt:** `20` × 8-byte FIFOs with `FLAGS[6]` TX overrun latch and global interrupt `uo_out[1]`.

## Quick Verification
```bash
python regress/run_regression.py
python verif/golden_model.py --seeds 20
python verif/run_mutations.py
```

## Physical Design Status (IHP 130 nm CMOS5L)

✅ **GDS CI PASSED** — run [`47972773408`](https://github.com/pivotvlsi/jane_street_asic_protocol_emulator/actions/runs/47972773408) (`857cc9b`, 2026-12-08). All precheck, DRC, LVS, and viewer jobs green. `0` DRT violations, `0` LVS errors, `30,111` nets matched clean. Timing closed across all corners (`timing__setup__wns = 0`, `timing__hold__wns = 0` at `50 MHz`). `19,454` synthesized instances (`10` SRAMs + `19,444` stdcells), `306,794 um²` stdcell area + `281,271 um²` SRAM area. See [`GDS_SPEC.md`](GDS_SPEC.md) for full physical design details.

## Architecture Flexibility

- **Software-Defined Protocols (Zero Fixed-Function Lock-In):** Every core executes from its own `256 × 16` SRAM loaded over SPI (`0x00..0x09`) at runtime, allowing any core to switch between UART, SPI, I2C, CAN, SWD, JTAG, USB LS, Manchester, LIN, HDLC, DShot, 1-Wire, PS/2, MIDI, WS2812, Servo PWM, or custom bit-level protocols without silicon respins.
- **Composable Single- & Multi-Core Pipelines:** Protocols can run standalone on one core or span multiple cores in a MIMD pipeline using `SHARED_0..3` valid-flag handshaking (e.g., 6-core Ethernet TX/RX or 2-core async UART RX).
- **Cycle-Accurate Timing & Open-Drain Control:** Each core has a dedicated 16-bit zero-wait countdown timer (`TIMER_L`/`TIMER_H`) for arbitrary baud rates and pulse widths, plus per-pin `PIN_DIR` (`uio_oe`) control for open-drain protocols like I2C and 1-Wire across two isolated 4-bit buses (`uio[3:0]` and `uio[7:4]`).
- **Runtime-Configurable Universal CRC:** The shared hardware CRC engine (`0x60..0x6F`) supports arbitrary widths (`1..31` bits), polynomials, seeds, input/output bit reflection, and XOR-out masks.
- **Live Non-Intrusive Debug:** The Two-Wire Debugger (`dvitantri_shodhana`) can halt, inspect registers/PC, or reprogram individual cores while the remaining cores continue running.

## Protocol Architectures (Software-Defined Firmware)

Each core loads 16-bit protocol firmware over SPI at runtime. Detailed firmware architecture notes are in [docs_index.md](docs_index.md) and:

| Protocol | Architecture Doc | Highlights |
|---|---|---|
| **CAN 2.0A** | [`can_architecture.md`](protocols/can/can_architecture.md) | 5-bit stuffing TX & unstuffing RX |
| **Ethernet (10BASE-T)** | [`ethernet_architecture.md`](protocols/ethernet/ethernet_architecture.md) | 6-core TX/RX pipeline with Manchester encoding |
| **I2C** | [`i2c_architecture.md`](protocols/i2c/i2c_architecture.md) | Open-drain Master & Slave (`START`/`ACK`/`STOP`) |
| **JTAG TAP** | [`jtag_architecture.md`](protocols/jtag/jtag_architecture.md) | `TCK`/`TMS`/`TDI`/`TDO` TAP controller |
| **Manchester** | [`manchester_architecture.md`](protocols/manchester/manchester_architecture.md) | IEEE 802.3 differential phase TX/RX |
| **SPI Master** | [`spi_master_architecture.md`](protocols/spi/spi_master_architecture.md) | Configurable Modes 0–3 (`CPOL`/`CPHA`) |
| **ARM SWD** | [`swd_architecture.md`](protocols/swd/swd_architecture.md) | Bidirectional `SWCLK`/`SWDIO` master with turnaround |
| **UART (8N1)** | [`uart_rx_dual_core.md`](protocols/uart/uart_rx_dual_core.md) | Dual-core async RX + TX |
| **USB Low-Speed** | [`usb_tx_architecture.md`](protocols/usb/usb_tx_architecture.md) | NRZI + bit-stuffing + CRC |

## Simultaneous Multi-Protocol Verification

Beyond unit, differential (`20` seeds × `500` cycles), mutation (`10/10` killed), and SymbiYosys formal proofs, the regression suite verifies concurrent multi-core execution across both `uio[3:0]` and `uio[7:4]` buses (see [`verification_scenarios.md`](verification_scenarios.md)):

- **10-Core Full-Chip Simultaneous ([`tb_10core_simultaneous.v`](verif/tb_10core_simultaneous.v)):** All 10 cores running concurrently (SPI Mode 0 Master, 4-stage MIMD pipeline, Timer+ALU, UART TX/RX, Manchester TX, Open-Drain + CRC-16-IBM, mid-run Two-Wire Debug halt/resume).
- **CAN + SWD + JTAG Simultaneous ([`tb_can_swd_jtag_simultaneous.v`](verif/tb_can_swd_jtag_simultaneous.v)):** CAN 2.0A TX/RX with 5-bit stuffing, ARM SWD Master with Target ACK BFM, and JTAG TAP Master with Target FSM BFM running concurrently.
- **SPI Modes 1/2/3 + I2C Slave ([`tb_spi_modes_i2c_slave_simultaneous.v`](verif/tb_spi_modes_i2c_slave_simultaneous.v)):** Cross-domain concurrent SPI Modes 1, 2, 3 (with `CPOL`/`CPHA` edge-checked BFMs) alongside I2C Slave Receiver + hardware ACK.
- **Extended Multi-Protocol Suites:** [`tb_lin_hdlc_dshot_simultaneous.v`](verif/tb_lin_hdlc_dshot_simultaneous.v) (LIN, HDLC, DShot), [`tb_onewire_ps2_midi_simultaneous.v`](verif/tb_onewire_ps2_midi_simultaneous.v) (1-Wire, PS/2, MIDI), [`tb_usb_ls_crc_simultaneous.v`](verif/tb_usb_ls_crc_simultaneous.v) (USB LS + CRC), and [`tb_ws2812_servo_ir_simultaneous.v`](verif/tb_ws2812_servo_ir_simultaneous.v) (WS2812, Servo PWM, IR NEC).

## Documentation Navigation
1. **[Master Feature Specification](features.md)**
2. **[Architecture Overview](arch.md)**
3. **[ISA Specification](isa_spec.md)**
4. **[Pin Mapping](pin_mapping.md)**
5. **[Verification Guide](verif_readme.md)**
6. **[Formal Verification Architecture](formal_verification.md)**
7. **[GDS & Physical Design Specification](GDS_SPEC.md)**
8. **[Limitations & Constraints](limitations.md)**
9. **[Judge Walkthrough & Demo](DEMO_WALKTHROUGH.md)**

---
## Protocol Support Tiers
To distinguish verification depth across supported protocols:

| Tier | Protocols / Coverage | Evidence |
| --- | --- | --- |
| **RTL / Cocotb-Verified** | UART, SPI, I2C, CAN, Debugger, Multi-core FIFO/Timer/CRC | `test/test_cocotb_protocols.py`, `formal/tb_formal_assertions.v` |
| **10-Core Simulation-Tested** | UART, SPI, I2C, CAN, SWD, JTAG, Manchester, Ethernet, 1-Wire, PS/2, MIDI, WS2812, Servo, IR, LIN, HDLC, DShot, USB LS + CRC | `verif/dasha_kendra_pariksha.py` (10/10 suites) |
| **Firmware-Assembled** | All 34 `.asm` protocol programs in `protocols/` | `द्वितीय_संस्करण_संयोजक` assembler in `verif/dasha_kendra_pariksha.py` |
| **Externally Validated** | Hardware RP2040/Tiny Tapeout host bridge (`bridge/bridge_pico.py`, updated to 10-core v2) | Pending live silicon bring-up after Tiny Tapeout fabrication |

---

*Built by [PivotVLSI](https://pivotvlsi.in/)*
