# Documentation Index

Organised reference for the v2-sram-10core 10-core protocol emulator ASIC.

---

## Architecture

| Document | Description |
|----------|-------------|
| [arch.md](arch.md) | Full-chip architecture diagram — 10-core cluster, SPI loader, debugger, TinyTapeout pin interface |
| [src/cpu_core_architecture.md](src/cpu_core_architecture.md) | 2-stage IF/EX pipelined 8-bit accumulator CPU core — pipeline stages, registers, MMIO map |
| [isa_spec.md](isa_spec.md) | 16-bit unified instruction format ISA specification |
| [src/decoder_architecture.md](src/decoder_architecture.md) | Combinational instruction decoder — opcode fields, ALU/memory/branch dispatch |
| [src/timer_arch.md](src/timer_arch.md) | Per-core 16-bit countdown timer with MMIO interface and hardware pipeline stalling |
| [src/fifo_architecture.md](src/fifo_architecture.md) | 8-byte circular buffer FIFO — 20 instances (RX+TX per core), flags, overrun detection |
| [src/crc_engine_architecture.md](src/crc_engine_architecture.md) | Universal CRC engine — SPI-configurable polynomial/seed/reflect, 2-stage pipelined LFSR |
| [src/debugger_architecture.md](src/debugger_architecture.md) | Two-wire debug interface — 16-bit serial frame protocol, HALT/RESUME/READ commands |
| [src/sram_interface_architecture.md](src/sram_interface_architecture.md) | IHP 256×16 SRAM black-box wrapper — SPI/core bus arbitration, physical placement |
| [pin_mapping.md](pin_mapping.md) | TinyTapeout interface pinout and bus multiplexing |
| [features.md](features.md) | Master feature specification and capability matrix |
| [limitations.md](limitations.md) | Known hardware/software limitations and constraints |

## Design (Protocol Microcode)

| Document | Description |
|----------|-------------|
| [src/spi_architecture.md](src/spi_architecture.md) | SPI slave interface bridging the external host to all 10 cores, SRAMs, FIFOs, and CRC engine |
| [protocols/usb/usb_tx_architecture.md](protocols/usb/usb_tx_architecture.md) | USB 1.1 Low-Speed TX — 3-core pipeline for serialising, bit-stuffing, and NRZI encoding |
| [protocols/uart/uart_rx_dual_core.md](protocols/uart/uart_rx_dual_core.md) | Dual-core UART RX — sampler core + processor core connected via shared registers |
| [protocols/can/can_architecture.md](protocols/can/can_architecture.md) | CAN bus — 2-core TX (bit stuffing) + RX (CRC feeding) |
| [protocols/ethernet/ethernet_architecture.md](protocols/ethernet/ethernet_architecture.md) | Ethernet — 6-core TX/RX pipeline with Manchester encoding |
| [protocols/i2c/i2c_architecture.md](protocols/i2c/i2c_architecture.md) | I2C — 7 variants: master/slave TX/RX, 10-bit addressing, arbitration |
| [protocols/jtag/jtag_architecture.md](protocols/jtag/jtag_architecture.md) | JTAG — single-core 4-wire TAP master |
| [protocols/manchester/manchester_architecture.md](protocols/manchester/manchester_architecture.md) | Manchester — single-core differential TX encoding |
| [protocols/spi/spi_master_architecture.md](protocols/spi/spi_master_architecture.md) | SPI master — all 4 modes, full-duplex (distinct from SPI slave loader) |
| [protocols/swd/swd_architecture.md](protocols/swd/swd_architecture.md) | SWD — single-core ARM Serial Wire Debug request/ACK master |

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
| [pdn_methodology.md](pdn_methodology.md) | Custom single-layer Metal4 PDN methodology — ExtendPowerStripes algorithm, SRAM pin mapping, via stacking, IRDropReport rationale |

## Project

| Document | Description |
|----------|-------------|
| [AGENTS.md](AGENTS.md) | Coding conventions — Sanskrit Devanagari naming, no auto-commit/push |
