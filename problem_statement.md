# Jane Street ASIC Emulator Contest - Problem Statement

Jane Street announced a hardware challenge to design an **open-source, general-purpose software-defined protocol emulator ASIC** targeting the IHP 130 nm CMOS5L PDK (`ihp-sg13cmos5l`) on Tiny Tapeout (`8x4` tile footprint).

## The Goal
The objective is to build a flexible programmable protocol engine optimized for:
- Sub-microsecond pin reading and driving
- Cycle-exact hardware timing and stalling
- Concurrent multi-protocol operation via firmware loaded over SPI

Targeted protocols include:
- **Core protocols:** UART, SPI (Modes 0–3), I2C (Master/Slave, 7/10-bit, Multi-master)
- **Extended & stretch protocols:** USB 1.1 Low-Speed, 10BASE-T Ethernet, JTAG, ARM SWD, CAN 2.0A/B, Manchester TX

## Architecture & Implementation Status (`v2-sram-10core`)
Our **10-Core Pipelined SRAM Protocol Emulator** ([`src/tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v)) pairs **10 independent 2-stage (`IF -> EX`) accumulator cores** with **10 dedicated `256 x 16` IHP SRAM macros** (`RM_IHPSG13_1P_256x16_c2_bm_bist`), **20 8-byte FIFOs**, **6 shared inter-core slots (`0x9..0xE` including CRC-32 at `0xD..0xE`)**, a **universal CRC-32 engine** (`sarvatrika_chakriya_punaravritti`), and a **10-core two-wire debugger** (`dvitantri_shodhana`):

- **10-Core Full-Chip Verification ([`verif/dasha_kendra_pariksha.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/dasha_kendra_pariksha.py)):** Verifies simultaneous 10-core execution across both pin domains (`uio[3:0]` for Cores 0–5, `uio[7:4]` for Cores 6–9), SPI SRAM/FIFO routing, UART/Manchester/SPI bit-banging, hardware timers, CRC-32/CRC-16-CCITT preload, shared-register arbitration, TX FIFO overrun flag handling, and two-wire debug halt/resume/inspection.
- **Cycle-Accurate Differential & Mutation Verification:** [`verif/golden_model.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/golden_model.py) passes `20` randomized seeds (`10,000` cycle comparisons, `0` mismatches) against `cpu_core` + `fifo` + `timer`; [`verif/run_mutations.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/run_mutations.py) kills `10/10` (`100%`) injected RTL faults.
- **Protocol Firmware Library (`protocols/`):** All `34` `.asm` programs across UART, SPI, I2C, Ethernet, USB, Manchester, CAN, SWD, and JTAG assemble cleanly to 16-bit v2 SRAM words via [`dasha_kendra_pariksha.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/dasha_kendra_pariksha.py).
