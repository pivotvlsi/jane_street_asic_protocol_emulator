# 10-Core Pipelined SRAM Protocol Emulator ASIC (`v2-sram-10core`)

An entry for the **Jane Street Hardware Challenge / ASIC Protocol Emulator Competition**, developed by **[PivotVLSI](https://pivotvlsi.in/)**, targeting the **IHP 130 nm CMOS5L PDK (`ihp-sg13cmos5l`)** on Tiny Tapeout (`8x4` tile slot, **50 MHz** clock target).

## Project Overview

Instead of fixed-function hardware UART/SPI/I2C blocks, this ASIC integrates **10 independent 2-stage (`IF -> EX`) 8-bit accumulator cores (`Core 0`–`Core 9`)**, each paired with a hard **`256 x 16` IHP SRAM macro (`RM_IHPSG13_1P_256x16_c2_bm_bist`)** dynamically programmed over an **SPI Mode 0** host bus (`0x00..0x09`). Two isolated 4-bit bidirectional I/O clusters (`uio[3:0]` for Cores 0–5, `uio[7:4]` for Cores 6–9), shared inter-core handshake registers (`SHARED_0..3`), per-core 16-bit timers and 8-byte RX/TX FIFOs (`20` total), a **Universal CRC-32 engine** (`sarvatrika_chakriya_punaravritti`), and a **10-core Two-Wire Debugger** (`dvitantri_shodhana`) enable simultaneous multi-protocol software-defined emulation.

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

Baseline run `46161641977` (captured in [`physical_design/`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/physical_design)) closed timing cleanly across all corners (`timing__setup__wns = 0`, `timing__hold__wns = 0` at `50 MHz`, `19,454` synthesized instances = `10` SRAMs + `19,444` stdcells, `306,794 um²` stdcell area + `281,271 um²` SRAM area, worst IR drop `298 uV`), while flagging `51` DRT shorts and a `4`-net LVS mismatch inside `sram_1/2/6/7` because `ROUTING_OBSTRUCTIONS` were unset and `1,105` stdcells sat above `sram_5..9`. [`src/config.json`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/config.json) has now been patched (`sram_5..9` moved to `y = 574.56`, `FP_MACRO_VERTICAL_HALO: 14`, `GRT_MACRO_EXTENSION: 1`, `30` pin-safe `ROUTING_OBSTRUCTIONS` on `Metal2/3/4`) and awaits GDS CI re-run for clean DRC/LVS signoff.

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
*Built by [PivotVLSI](https://pivotvlsi.in/)*
