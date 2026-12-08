# Documentation Index

Organised reference for the v2-sram-10core 10-core protocol emulator ASIC.

---

## Architecture

| Document | Description |
|----------|-------------|
| [arch.md](arch.md) | Full-chip architecture diagram — 10-core cluster, SPI loader, debugger, TinyTapeout pin interface |
| [src/cpu_core_architecture.md](src/cpu_core_architecture.md) | 2-stage IF/EX pipelined 8-bit accumulator CPU core — pipeline stages, registers, MMIO map |
| [isa_spec.md](isa_spec.md) | 16-bit unified instruction format ISA specification |
| [src/timer_arch.md](src/timer_arch.md) | Per-core 16-bit countdown timer with MMIO interface and hardware pipeline stalling |
| [pin_mapping.md](pin_mapping.md) | TinyTapeout interface pinout and bus multiplexing |
| [features.md](features.md) | Master feature specification and capability matrix |
| [limitations.md](limitations.md) | Known hardware/software limitations and constraints |

## Design (Protocol Microcode)

| Document | Description |
|----------|-------------|
| [src/spi_architecture.md](src/spi_architecture.md) | SPI slave interface bridging the external host to all 10 cores, SRAMs, FIFOs, and CRC engine |
| [protocols/usb/usb_tx_architecture.md](protocols/usb/usb_tx_architecture.md) | USB 1.1 Low-Speed TX — 3-core pipeline for serialising, bit-stuffing, and NRZI encoding |
| [protocols/uart/uart_rx_dual_core.md](protocols/uart/uart_rx_dual_core.md) | Dual-core UART RX — sampler core + processor core connected via shared registers |

## Firmware / Demo

| Document | Description |
|----------|-------------|
| [DEMO_WALKTHROUGH.md](DEMO_WALKTHROUGH.md) | Judge demo kit — quick-start verification commands, formal proofs, expected results |
| [problem_statement.md](problem_statement.md) | Jane Street ASIC competition problem statement and v2-sram-10core implementation status |
| [README.md](README.md) | Top-level project overview, key features, verification commands, physical design status |

## Verification

| Document | Description |
|----------|-------------|
| [verif_readme.md](verif_readme.md) | Verification suite user guide — prerequisites, regression, golden-model, and formal test instructions |
| [formal_verification.md](formal_verification.md) | Formal verification methodology — SymbiYosys SVA, differential co-simulation, mutation testing |
| [verification_scenarios.md](verification_scenarios.md) | Detailed scenarios for full-chip 10-core simultaneous multi-protocol testing |
| [audit.md](audit.md) | Deep environment audit of every RTL, test, formal, verification, and config file on the branch |

## Physical Design

| Document | Description |
|----------|-------------|
| [GDS_SPEC.md](GDS_SPEC.md) | GDS physical design and silicon implementation spec — floorplan, macros, routing, IR drop |
| [pd_fix.md](pd_fix.md) | Root cause analysis of all PD failures: DRT/LVS from run 46161641977 (config patch) and bus bar LVS regression from run 47878916181 (removed in 857cc9b) |

## Project

| Document | Description |
|----------|-------------|
| [AGENTS.md](AGENTS.md) | Coding conventions — Sanskrit Devanagari naming, no auto-commit/push |
