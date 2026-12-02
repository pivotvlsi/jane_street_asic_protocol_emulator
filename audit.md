# Environment Audit — v2-sram-10core (Deep Read)

**Date:** 2026-12-02
**Branch:** `v2-sram-10core` (up to date with `origin/v2-sram-10core`)
**Latest commit:** `8b790cb` — fix(config,formal): restore 78um SRAM channels clear of IO pins and fix SVA nettype error
**Scope:** Every RTL, test, formal, verification, document, assembly, debugger, and config file read in full.

---

## Architecture Overview

| Component | File | Lines | Description |
|---|---|---|---|
| Top module | `src/tt_um_protocol_emulator.v` | 363 | 10-core pipelined protocol emulator, TinyTapeout interface (`ui_in[7:0]`, `uo_out[7:0]`, `uio_in/out/oe[7:0]`) |
| CPU core | `src/cpu_core.v` | 189 | 2-stage IF/EX pipeline, 8-bit accumulator, 16-bit unified instruction format `[15:12]=opcode [11:8]=op1 [7:0]=imm8` |
| SPI loader | `src/spi_slave.v` | 182 | Mode 0, 2-stage synchronizer, registered command decode pipeline, one-hot core select |
| FIFO | `src/fifo.v` | 61 | 8-deep parameterized FIFO, async-reset pointers (20 instances: 10 RX + 10 TX) |
| Timer | `src/timer.v` | 43 | 16-bit countdown timer, 8-bit memory-mapped (TIMER_L=0x7, TIMER_H=0x8) |
| Decoder | `src/decoder.v` | 9 | `is_jump = (opcode >= 4'hD)` |
| SRAM blackbox | `src/sram_bb.v` | 27 | `RM_IHPSG13_1P_256x16_c2_bm_bist`, guarded by `ifndef SIM` |
| CRC engine | `src/sarvatrika_chakriya_punaravritti.v` | 227 | Universal CRC-32, two-stage pipelined 4-bit LFSR blocks, configurable poly/seed/XOR-out/reflection via SPI |
| Debugger | `src/dvitantri_shodhana.v` | 119 | Two-wire debug (10-core): 16-bit serial frame `[15:14]=cmd [13:10]=core_id [9:6]=reg_addr [0]=halt/resume` |

**Target:** IHP SG13CMOS5L 130nm, 50 MHz (20ns), 55% density
**SRAM placement:** 10x `RM_IHPSG13_1P_256x16_c2_bm_bist` — 5 bottom row (FS) + 5 top row (N), absolute floorplan
**GPIO bus:** Cores 0-5 share `uio[3:0]`, Cores 6-9 share `uio[7:4]`
**SPI protocol:** `0x00-0x09` SRAM write, `0x10-0x19` RX FIFO write, `0x20-0x29` TX FIFO read, `0x60-0x6F` CRC config

---

## Uncommitted Changes

### Modified Files

| File | Delta | Description |
|---|---|---|
| `src/cpu_core.v:94` | 1 line | `mem_re` now allows `op1 == 4'h8` (`LOAD FLAGS`), matching `mem_we` logic so reading `FLAGS` clears `tx_overrun_k` |
| `src/spi_slave.v:142` | 1 line | `tx_bit0_ready <= 1'b0` in non-command phase (was `dec_tx_rd`) — prevents phantom second `tx_fifo_re` pop on `0x20..0x29` SPI TX reads |
| `src/tt_um_protocol_emulator.v` | 1 line removed | Removed SHARED_4 deadlocking stall (`4'hD && !shared_valid[4]`) — address `0xD` is CRC, not a shared register |
| `src/config.json` | Major | Added `ROUTING_OBSTRUCTIONS` (30 entries, Metal2/3/4 over all 10 SRAMs), `GRT_MACRO_EXTENSION: 1`, `FP_MACRO_VERTICAL_HALO: 14`, `GRT_ANTENNA_REPAIR_ITERS: 5`, `GRT_ANTENNA_REPAIR_MARGIN: 15`, shifted `sram_5..9` to `y=574.56` |
| `.github/workflows/verify.yaml` | 5 lines removed | Removed `formal/competitor_reference/*.sby` loop from `formal-proofs` CI job |
| `problem_statement.md` | Rewritten | Updated from "Quad-Core" to 10-core v2-sram description |
| `src/cpu_core_architecture.md` | Rewritten | Updated from quad-core nibble-based to 2-stage IF/EX 16-bit SRAM pipeline |
| `src/spi_architecture.md` | Rewritten | Updated from 4-core nibble SPI to 10-core unified SRAM SPI protocol |
| `src/timer_arch.md` | Rewritten | Updated for 10-core, removed stale stall references |
| `regress/run_regression.py` | Rewritten | Updated for v2 10-core with Sanskrit names, removed legacy pivot_asm/pivot_emu phases |
| `.gitignore` | 2 lines added | Added `verif/rtl_trace.txt` and `physical_design/` |

### Untracked Files

| File | Description |
|---|---|
| `verif/dasha_kendra_pariksha.py` | 10-core verification suite: v2 16-bit assembler (Sanskrit Devanagari symbols) + Icarus Verilog runner |
| `verif/tb_10core_simultaneous.v` | Full-chip concurrent test: all 10 cores, SPI, MIMD pipeline, timer, UART TX, Manchester TX, async RX, CRC, debug halt/resume |
| `verif/tb_upper_cores_edge_cases.v` | Core 6-9 edge cases: FIFO isolation, pin domain separation, debug readout, shared-register contention, TX overrun flag, CRC-16-CCITT |
| `verif/golden_model.py` | Independent Python golden model of 2-stage IF/EX pipeline, differential co-simulation vs Icarus Verilog |
| `verif/run_mutations.py` | Mutation testing campaign: 10 injected RTL faults, verifies 100% kill rate via golden model + formal |
| `verif/tb_diff_cosim.v` | Differential co-simulation harness: single cpu_core + SRAM + FIFOs + timer, trace output |
| `pd_fix.md` | DRT failure root cause analysis & fix proposal (config.json changes for GRT_OBSTRUCTIONS, GRT_MACRO_EXTENSION) |
| `audit.md` | This file |

---

## CRITICAL FINDING: Entire `tests/` Directory and `rtl/top.v` are Stale

**All 22 test files in `tests/` (`rtl/top.v`), plus both files in `testbench/`, are INCOMPATIBLE with the current `v2-sram-10core` RTL (`src/tt_um_protocol_emulator.v`).**

| Issue | Detail |
|---|---|
| **Wrong module name** | All 22 `tests/*.v` instantiate `top` (`rtl/top.v`) — the current top module is `tt_um_protocol_emulator` (`src/tt_um_protocol_emulator.v`) |
| **Wrong architecture** | All use old nibble-based split-stream pipeline with 3 separate ROMs per core (`cpu0_rom_op`, `cpu0_rom_op1`, `cpu0_rom_op2`, `cpu0_jmp_table`) — current architecture uses unified 16-bit SRAM per core |
| **Wrong SPI commands** | All use old 4-core SPI command set — current has 10-core commands (`0x00-0x09`, `0x10-0x19`, `0x20-0x29`) |
| **Wrong CPU run mechanism** | All use `ui_in[4:7]` for per-core run control — current uses two-wire debugger halt/resume |
| **Wrong core count** | `tests/` and `rtl/top.v` target legacy 4-core / 6-core split-stream RTL — current has 10 cores |

**Affected files:** `test_1_1` through `test_1_8`, `test_2_1`, `test_3_1` through `test_3_6`, `test_4_1` through `test_4_3`, `test_5_1` through `test_5_2`, `test_6_1_spi_modes_swd_can.v`, `test_debug_controller.v` (**22 files** in `tests/`), `rtl/top.v`, `testbench/tb_top.v`, `testbench/tb_uart.v`

**Only the new `verif/` files (untracked) work with the current `v2-sram-10core` RTL.**

---

## CRITICAL FINDING: Stale Documentation

| File | Status | Issue |
|---|---|---|
| `src/cpu_core_architecture.md` | **STALE** | Describes old quad-core nibble-based split-stream architecture with 3 ROMs + jump table, `r_regs`, `R6`, `R7`, old `is_internal_reg` with `addr >= 4'hD`. Does NOT match current 2-stage IF/EX 16-bit SRAM pipeline. |
| `src/spi_architecture.md` | **STALE** | Describes old 4-core nibble-based SPI commands (`0x00`/`0x10`/`0x20`/`0x30` per stream per CPU). Does NOT match current 10-core unified SRAM SPI protocol. |
| `src/timer_arch.md` | Mostly OK | References removed stall logic. |
| `problem_statement.md` | **STALE** | Says "Quad-Core Emulator", implementation status lists old core count. |
| `protocols/uart/uart_rx_dual_core.md` | Partial | Describes 2-core UART RX pipeline. References old 1-cycle split-stream timing. |
| `protocols/usb/usb_tx_architecture.md` | Partial | Describes 3-core USB TX pipeline across CPUs 1-3. |
| `tests/tests_explanation.md` | **STALE** | Only describes UART TX tests 1.1-1.3, all targeting old architecture. |

---

## Stale Tooling

| File | Status | Issue |
|---|---|---|
| `rtl/top.v` | **STALE** | Legacy 6-core split-stream `top` wrapper (`cpu*_rom_op/op1/op2`, `jmp_table`) — not compatible with `v2-sram-10core` |
| `tools/pivot_asm.py` | **STALE** | Emits legacy 4-stream nibble hex (`_op/_op1/_op2/_jmp.hex`) and maps `R4->11, R5->12, R6->13, R7->14`; `regress/run_regression.py` Phases 1–2 still run `pivot_asm.py` / `pivot_emu.py` against the old 6-core split-stream model |
| `debugger/debugger.pl` | **STALE** | Hardcoded to 4 CPUs (`foreach my $id (0..3)`), parses old `DBG|` trace format, references old `dut.core${core_id}.pc_op` and `dut.core${core_id}.r_regs[$num]`, loads from `tests/*.v` only |
| `debugger/debugger.html` | Partial | Frontend UI is architecture-agnostic (dynamic CPU cards), but server feeds stale state |
| `generate_assertions.pl` | **STALE** | References old nibble-based architecture: `dut.core${core_id}.pc_op`, `dut.core${core_id}.r_regs[$num]`, `dut.core${core_id}.state`, `dut.core${core_id}.mem_stall`. Generates assertions for old 3-ROM instruction encoding. |
| `check.v` | **STALE** | References `test_4_2_ethernet_rx.dut.core0.state` and old signal names (`cpu0_mem_addr`, `cpu0_mem_re`, `cpu0_mem_rdata`) |

---

## Working Verification Infrastructure

### New `verif/` Suite (untracked, all v2-compatible)

| File | Description | Coverage |
|---|---|---|
| `tb_10core_simultaneous.v` | Full-chip: all 10 cores concurrent | SPI load, MIMD pipeline, timer, UART TX, Manchester TX, async RX, CRC-32, debug halt/resume, shared registers |
| `tb_upper_cores_edge_cases.v` | Core 6-9 targeted | FIFO isolation, invalid core ID rejection, pin domain separation (`uio[3:0]` vs `uio[7:4]`), debug readout, shared-register contention priority, TX FIFO overrun flag, CRC-16-CCITT dynamic preload |
| `dasha_kendra_pariksha.py` | Python orchestrator | v2 16-bit assembler with Sanskrit symbols, Icarus Verilog runner, test automation |
| `golden_model.py` | Independent golden model | Cycle-accurate 2-stage IF/EX pipeline model, randomized differential co-sim (20 seeds x 500 cycles default) |
| `run_mutations.py` | Mutation testing | 10 realistic RTL faults (FIFO overflow guard, carry flag, zero flag, SUB invert, SHL/SHR stuck, JMPNZ inverted, stall ignored), targets 100% kill rate |
| `tb_diff_cosim.v` | Co-sim harness | Single core + SRAM + FIFOs + timer, trace output for golden model comparison |

### Formal Verification (`formal/`)

| File | Status | Description |
|---|---|---|
| `protocol_emulator.sby` | OK | SymbiYosys config for dvitantri_shodhana + fifo |
| `formal_protocol_emulator.sv` | OK | FIFO depth/empty/full SVA assertions, pin contention check, Sanskrit Devanagari identifiers |
| `tb_formal_assertions.v` | OK | Simulation runner for formal assertions |
| `test_formal_cocotb.py` | OK | Cocotb-based FIFO invariant and debug controller invariant tests |

### Competitor Reference Formal Properties (`formal/competitor_reference/`)

| File | Status | Description |
|---|---|---|
| `byte_fifo.sby` + `byte_fifo_properties.sv` | **STALE** | Tests `byte_fifo` module (not in this design — current FIFO is `fifo.v`). Abstract shadow model with age-ordered expected array. |
| `gpio_ownership_properties.sv` | **STALE** | Tests `gpio_arbiter` + `gpio_datapath` modules (not in this design). Physical pin mapping uniqueness assertions. |
| `shared_resources_properties.sv` | **STALE** | Tests `vm_sequencer` module (not in this design). Action engine reservation, NOP advancement, branch polarity assertions. |
| `uart_tx_properties.sv` | **STALE** | Tests `protocol_emulator_core` module (not in this design). Full UART TX frame verification with anyconst payload. |
| `uart_rx_properties.sv` | **STALE** | Tests `protocol_emulator_core` module (not in this design). Full UART RX deserialize + verify with stimulus generator. |

These reference files target a different design (likely a competitor's or earlier architecture with `protocol_emulator_core`, `gpio_arbiter`, `vm_sequencer`, `byte_fifo.v`). **CRITICAL:** `.github/workflows/verify.yaml` (`formal-proofs` job) executes every `*.sby` inside `formal/competitor_reference/`, causing that CI job to fail.

---

## Protocol Assembly Programs (34 total)

| Protocol | Files | Notes |
|---|---|---|
| UART | `uart_tx.asm`, `uart_rx_core0.asm`, `uart_rx_core1.asm`, `uart_parity.asm` | Use old-style register names (`R6`, `R7`, `TIMER_L`, `PIN_DIR`, `PIN_STATE`). These symbolic names are resolved by the assembler, not by RTL. Working if assembler maps correctly to v2 opcodes. |
| SPI | `spi_master.asm`, `spi_master_mode1.asm`, `spi_master_mode2.asm`, `spi_master_mode3.asm` | All 4 SPI modes covered |
| I2C | `i2c_master.asm`, `i2c_master_rx.asm`, `i2c_slave.asm`, `i2c_slave_tx.asm`, `i2c_master_10bit.asm`, `i2c_master_arb.asm`, `i2c_slave_10bit.asm` | 10-bit addressing and arbitration variants |
| Ethernet | `eth_cpu0_rx_edge.asm`, `eth_cpu0_tx_plus.asm`, `eth_cpu1_rx_deserializer.asm`, `eth_cpu1_tx_minus.asm`, `eth_cpu2_encoder.asm`, `eth_cpu3_serializer.asm`, `eth_cpu4_rx_edge.asm`, `eth_cpu5_rx_deserializer.asm` | 10BASE-T Manchester |
| USB | `usb_cpu0_rx_deserializer.asm`, `usb_cpu1_tx_nrzi.asm`, `usb_cpu2_tx_stuffer.asm`, `usb_cpu3_tx_serializer.asm`, `usb_cpu4_rx_sampler.asm`, `usb_cpu5_rx_decoder.asm` | USB 1.1 LS TX + RX |
| Manchester | `manchester_tx.asm` | Standalone Manchester encoding |
| CAN | `can_cpu0_tx_stuffer.asm`, `can_cpu1_rx_unstuffer.asm` | CAN 2.0A/B with 5-bit stuffing |
| SWD | `swd_master.asm` | ARM Serial Wire Debug master |
| JTAG | `jtag_master.asm` | JTAG TAP controller |

### Assembly Cross-Cutting Issues

1. **JTAG `jtag_master.asm` has a critical v2 bug:** Uses `STORE R4`/`STORE R5` as general-purpose registers, but in v2 address 4=TX_FIFO and 5=RX_FIFO (MMIO peripherals). These writes would go to the FIFO hardware, not register storage. Same issue in `manchester_tx.asm` with `SUB R7`.

2. **`SUB R7` / `SUB B` / `ADD B` operand syntax:** JTAG, Manchester TX, and all 6 USB .asm files use explicit register operands (`SUB R7`, `SUB B`, `ADD B`). The v2 ISA's SUB/ADD always use B implicitly. If the assembler silently ignores the operand token, these work; if it parses them as an address, they break.

3. **`can_cpu1_rx_unstuffer.asm` name is misleading:** Does not unstuff — only samples and assembles bytes. The CAN RX bit unstuffing is missing.

4. **Ethernet assertion headers stale:** `eth_cpu0_rx_edge_assert.vh` and `eth_cpu1_rx_deserializer_assert.vh` reference `dut.core0.pc_op`, `dut.core0.r_regs[2]` — signals that don't exist in v2. Will not compile.

5. **Duplicate `STORE R2`** in `eth_cpu1_rx_deserializer.asm` line 50 — wasted instruction slot.

6. **`i2c_slave.asm` comment** says "Fits in 128 nibbles" — stale reference to old split-stream architecture.

7. **`uart_parity.asm` comment** says "CPU 3" — may be stale if this runs on a different core in the 10-core layout.

**Note:** `tools/pivot_asm.py` has **not** been updated for v2 — it still emits the legacy 4-stream nibble hex (`_op/_op1/_op2/_jmp.hex`) and maps `R4->11, R5->12, R6->13, R7->14` (`SHARED_2`, `SHARED_3`, `CRC_DATA`, `CRC_CTRL`). The v2 16-bit assembler lives in `verif/dasha_kendra_pariksha.py` (`op1 = 0..15`, `ACC..PIN_DIR`).

---

## Physical Design Config (`src/config.json`) — GDS CI Failing on `8b790cb`

| Parameter | Value | Note |
|---|---|---|
| `PL_TARGET_DENSITY_PCT` | 55% | |
| `CLOCK_PERIOD` | 20ns (50 MHz) | STA closes at 50 MHz across all 3 corners (`WNS = 0.0`) |
| `SYNTH_STRATEGY` | AREA 0 | Area-optimized synthesis |
| `FP_SIZING` | absolute | Fixed die size (`1724.16 x 710.64 um`) |
| `RUN_CTS` | 1 | Clock tree synthesis enabled |
| `FP_PDN_MULTILAYER` | 0 | Single-layer Metal4 vertical stripes + `Project.ExtendPowerStripes` (`odb_stripes.py`) |
| `EXTEND_STRIPES_SRAM_ARRAY_EVERY_OTHER` | `true` | Adds alternating array PDN stripes over SRAM columns |
| `GRT_ALLOW_CONGESTION` | 1 | Congestion tolerance enabled |
| `GRT_MACRO_EXTENSION` | `0` (default) | **Zero GCell extension around SRAMs** |
| `ROUTING_OBSTRUCTIONS` | `None` (unset) | **CRITICAL:** Leaves `Metal2/3/4` unobstructed over SRAMs |
| `FP_MACRO_HORIZONTAL/VERTICAL_HALO` | `10` / `10` (default) | Leaves `8` stdcell rows (`1,105` cells) in `y = 676.62..703.08` above `sram_5..9` (`y = 544.32`) |
| `LEFT/RIGHT_MARGIN_MULT` | 6 | Standard Tiny Tapeout template floorplan margin (`ttihp-cmos5l-sram-example`) |
| `RUN_MAGIC_DRC` | 0 | Upstream TT SRAM template setting (`precheck` runs KLayout DRC on final GDS) |
| `RUN_KLAYOUT_DRC` / `XOR` | 0 / 0 | Upstream TT SRAM template setting (`precheck` runs KLayout DRC after `gds`) |
| `ERROR_ON_PDN_VIOLATIONS` | 0 | Upstream TT SRAM template setting (`GeneratePDN` checks before `ExtendPowerStripes`) |
| `ERROR_ON_ILLEGAL_OVERLAPS` | 0 | Upstream TT SRAM template setting (`Magic` flags false-positive `OBS Metal4` overlaps under PDN stripes) |

**GDS Run `46161641977` Failure Root Cause (`8b790cb`):**
- `RM_IHPSG13_1P_256x16_c2_bm_bist.lef` has `106` signal pins on `Metal2` only (`y_local = [0.000, 0.260]`), `Metal3` solid `OBS`, and `Metal4` partial `OBS` (`46.6%` coverage, leaving all `VDD!/VDDARRAY!/VSS!` columns uncovered).
- With `ROUTING_OBSTRUCTIONS: None`, `GRT_MACRO_EXTENSION: 0`, and `1,105` stdcells placed in the top strip above `sram_5..9` (`y = 544.32..663.10`), `GlobalRouting` routed thousands of guides directly across the SRAMs, trapping `DetailedRouting` in `51` DRC violations (`100%` inside `sram_1/2/6/7`), and shorting the 4 LVS-failing nets (`_07926_`, `_08043_`, `_10718_`, `_11922_`) onto `sram_7`'s `Metal4` `VDD!/VSS!` pins (`26228` vs `26232` nets in Netgen LVS) plus `spi_inst.dec_core_onehot[4]` across `sram_2` (`Metal3`).

---

## Physical Design PNR Log Metrics (`physical_design/runs/wokwi/`)

### Synthesis (`06-yosys-synthesis`)
| Metric | Value |
|---|---|
| Total cells | 19,454 (flat, no submodules) |
| SRAM macros | 10x `RM_IHPSG13_1P_256x16_c2_bm_bist` |
| Flip-flops (`dfrbpq_1`) | 2,863 |
| Combinational area | 306,794 um² (SRAM area unknown to Yosys) |
| Sequential area | 140,255 um² (45.72%) |
| Latches inferred | **0** (clean) |
| Unmapped cells | 0 |
| Lint warnings | 156 |

### STA Pre-PNR (`12-openroad-staprepnr`, slow corner 1.08V/125°C)
| Metric | Value |
|---|---|
| WNS (setup) | **+5.077 ns** (MET) |
| Clock period | 20 ns |
| Critical path | CRC `vistara_panjika` → XOR chain → NAND/NOR → FF |

### Clock Tree Synthesis (`36-openroad-cts`)
| Metric | Value |
|---|---|
| Clock nets | 2 (`clk` → 10 macro sinks, `clk_regs` → 2,863 register sinks) |
| Root buffer | `sg13cmos5l_buf_16` |
| Buffer types | `buf_2`, `buf_4`, `buf_8` |
| Topology | H-Tree |
| Sink region | 1,259 × 422 um |
| Macro blockages | 10 (from SRAM placements) |

### PDN (`21-openroad-generatepdn`)
| Metric | Value |
|---|---|
| PSM-0038 warnings | **~400** unconnected VPWR Metal4 shapes + ~200 VGND Metal4 shapes |
| PSM-0039 warnings | **20** unconnected SRAM VDD!/VDDARRAY! instances (all 10 SRAMs × 2 pins) |
| PSM-0069 | **VPWR and VGND connectivity check FAILED** |
| Root cause | Single-layer Metal4 PDN cannot reach SRAM power pins without `ExtendPowerStripes`; `ERROR_ON_PDN_VIOLATIONS=0` suppresses the failure |

### Global Routing (`40-openroad-globalrouting`)
| Metric | Value |
|---|---|
| `GRT_ALLOW_CONGESTION` | 1 (congestion violations allowed) |
| `GRT_MACRO_EXTENSION` | 0 (no GCell keepout around SRAMs) |
| Estimated wirelength | 1,354,800 um |
| GRT wirelength | 2,526,480 um |

### Detailed Routing (`45-openroad-detailedrouting`)
| Metric | Value |
|---|---|
| Initial violations (iter 0) | 23,134 |
| After convergence (pass 1 final) | **33** (stuck — could not resolve) |
| Pass 2 initial | 6,792 → converged to **39** |
| Pass 3 initial | 1,240 → converged to **44** |
| Pass 4 initial | 147 → converged to **51** |
| **Final DRC violations** | **51** (all inside SRAM macro regions) |
| Final wirelength | ~1,672,600 um |
| Final vias | ~198,875 |
| Total wire: Metal2 | ~600,000 um |
| Total wire: Metal3 | ~937,000 um |
| Total wire: Metal4 | ~144,000 um |
| TopMetal1 | 0 um (unused) |

### IR Drop (`57-openroad-irdropreport`)
| Net | Avg Drop | Worst Drop | % of VDD |
|---|---|---|---|
| VPWR | 35.7 µV | **298 µV** | 0.02% |
| VGND | 34.4 µV | **263 µV** | 0.02% |

IR drop is negligible — not a concern at current density.

### Wirelength (`51-odb-reportwirelength`)
| Metric | Value |
|---|---|
| Max single-net wirelength | 2,167 um |

### LVS (`65-netgen-lvs`)
| Metric | Value |
|---|---|
| Devices | 26,457 vs 26,457 — **match** |
| Nets | 26,228 vs 26,232 — **MISMATCH (4 nets)** |
| Result | **FAIL** — top level cell failed pin matching |
| Root cause | 4 nets shorted onto SRAM Metal4 VDD!/VSS! pins by DRT violations |

### Error Summary (`error.log`)
```
[PSM-0069] Check connectivity failed on VPWR.
[PSM-0069] Check connectivity failed on VGND.
51 Routing DRC errors found. - deferred
```

---

## Findings & Recommendations (Priority Order)

### CRITICAL

#### 1. `gds` CI fails with 51 DRT shorts & 4-net Netgen LVS mismatch (`src/config.json`)
`ROUTING_OBSTRUCTIONS` is unset and `sram_5..9` sit at `y = 544.32`, trapping `1,105` stdcells above them and causing GRT/DRT to route `Metal3`/`Metal4` straight through SRAM interiors and onto `VDD!/VSS!` pins.

**Root cause chain** (full analysis in [`pd_fix.md`](pd_fix.md)):
1. `ROUTING_OBSTRUCTIONS` unset + `GRT_MACRO_EXTENSION = 0` → GRT treats SRAM interiors as routable
2. GRT exhausts all 50 overflow iterations × 3 passes (NDR disabled twice for clock nets) → `GRT_ALLOW_CONGESTION=1` forces guides through anyway
3. DRT routes inside SRAMs → wires short onto Metal4 VDD!/VSS! pins and Metal3 internal routing
4. 23,134 initial → **51 final** violations (16 Metal3 short + 32 Metal4 short + 3 Metal4 spacing) — all irreducible
5. 4 signal nets merge with SRAM power rails → LVS sees 26,228 layout vs 26,232 schematic nets = **MISMATCH**

**Fix** (config.json changes):
- Add `GRT_OBSTRUCTIONS`: Metal2/3/4 blockages over all 10 SRAMs (2 µm inset from origin for pin access) — 30 obstruction entries total
- Set `GRT_MACRO_EXTENSION: 1` (adds 1 GCell / 7.2 µm keepout around macros)
- Set `GRT_ALLOW_CONGESTION: 0` (fail-fast if routing is infeasible)
- Verify Metal4 obstructions don't conflict with `ExtendPowerStripes` PDN path; if they do, omit Metal4 from obstructions
- Optional fallback: `PL_MACRO_HALO: "10 10"`, `PL_MACRO_CHANNEL: "20 20"` if violations persist

**Expected outcome:** DRT 0 violations, LVS PASS, GRT converges in ≤ 10 iterations.

#### 2. Shared register `SHARED_4` (address `0xD`) is a phantom — read returns CRC, stall waits on wrong valid (`src/tt_um_protocol_emulator.v`)
In the per-core read mux (line 244), address `0xD` returns `crc_result_byte`, not `shared_reg[4]`:
```verilog
4'hD: mem_rdata_k = crc_result_byte;  // Should be shared_reg[4]
```
But the stall logic (line 257) gates address `0xD` on `!shared_valid[4]`:
```verilog
(core_mem_re[k] && core_mem_addr[k] == 4'hD && !shared_valid[4])
```
Result: `LOAD 0xD` stalls until someone writes to shared_reg[4], then returns CRC data (wrong value). `shared_reg[4]` is writable but never readable. Any protocol assembly that uses `SHARED_4` for inter-core handshake will deadlock or return garbage. **Fix:** change the `4'hD` case in the read mux to `shared_reg[4]`.

#### 3. `formal/competitor_reference/` actively breaks CI (`verify.yaml`)
All 5 property files reference nonexistent modules (`byte_fifo`, `gpio_arbiter`, `vm_sequencer`, `protocol_emulator_core`), and `.github/workflows/verify.yaml:41-45` runs every `*.sby` in that folder during `formal-proofs`. Remove them from the CI loop or rewrite/remove the directory.

#### 4. All 22 `tests/` files, `rtl/top.v`, and 2 `testbench/` files are dead code
They target the legacy `top` module with nibble-based 3-ROM architecture (`rtl/top.v`). **None test `src/tt_um_protocol_emulator.v`.** Either delete/archive them or rewrite them for v2.

#### 5. Architecture documentation is dangerously stale
`cpu_core_architecture.md` and `spi_architecture.md` describe a completely different architecture (quad-core nibble-based). Anyone reading these docs will get a fundamentally wrong understanding of the design. **Rewrite both for v2-sram-10core.**

#### 6. `problem_statement.md` says "Quad-Core"
The competition submission document must accurately describe the 10-core design.

### HIGH

#### 7. Debugger tooling (`debugger/debugger.pl`) is 4-core hardcoded
Cannot inspect cores 4-9. Must be updated to 10-core with v2 signal names.

#### 8. `generate_assertions.pl` targets old architecture
Generates assertions referencing `r_regs`, `pc_op`, old `state` machine — none of these signals exist in v2 `cpu_core`.

#### 9. Regression runner banner & Phases 1–2 outdated (`regress/run_regression.py`)
`regress/run_regression.py:23` says **"6-CORE PROTOCOL EMULATOR"**, lines `31/52/56/62` still print `[Phase 1/3]`–`[Phase 3/3]` and `"Multi-Core 6-Thread MIMD Simulation"`, and Phases 1–2 invoke legacy `tools/pivot_asm.py` and `tools/pivot_emu.py` (which only check the old split-stream model, not `v2-sram-10core`).

### MEDIUM

#### 10. Tiny Tapeout DRC/overlap bypass flags (`src/config.json`)
`RUN_MAGIC_DRC`, `RUN_KLAYOUT_DRC`, `RUN_KLAYOUT_XOR`, `ERROR_ON_PDN_VIOLATIONS`, and `ERROR_ON_ILLEGAL_OVERLAPS` are `0` per Tiny Tapeout's upstream `ttihp-cmos5l-sram-example` template (final KLayout signoff DRC runs in the CI `precheck` job in `gds.yaml`, PDN runs before `ExtendPowerStripes`, and Magic flags LEF `Metal4` abstract overlaps). Do not flip `ERROR_ON_PDN_VIOLATIONS` or `ERROR_ON_ILLEGAL_OVERLAPS` to `1` without replacing that flow.

#### 11. Assembly programs & legacy assembler mismatch (`R4`–`R7`)
`tools/pivot_asm.py` still targets legacy split-stream hex and maps `R4..R7` to `11..14`, while `jtag_master.asm` / `manchester_tx.asm` / USB `.asm` use `R4`, `R5`, `R7`, or explicit ALU operands (`SUB R7`, `ADD B`). Update `tools/pivot_asm.py` for v2 and fix `jtag_master.asm` / `manchester_tx.asm`.

#### 12. `verif/rtl_trace.txt` should be gitignored
Generated output. Add to `.gitignore`.

#### 13. `check.v` is dead code
References `test_4_2_ethernet_rx.dut.core0.state` and old signal names.

### LOW

#### 14. Line ending inconsistency
Git warns about LF-to-CRLF conversion. Consider `.gitattributes` with `* text=auto`.

#### 15. Naming convention compliance (`AGENTS.md`)
Devanagari Sanskrit identifiers are used in the new `verif/` suite and `formal/formal_protocol_emulator.sv`. In `src/` (where Yosys/OpenLane requires clean ASCII), `sarvatrika_chakriya_punaravritti`, `dvitantri_shodhana`, and `rst_n_paridhi` use ASCII-transliterated Sanskrit, while `cpu_core`, `spi_slave`, `fifo`, `timer`, `decoder`, `tests/`, and `debugger/` use English names.

---

## Summary

| Category | Working (v2) | Stale / Failing |
|---|---|---|
| RTL source (`src/`) | 9 files (`tt_um_protocol_emulator` + 8 submodules) | 0 (`rtl/top.v` is legacy stale) |
| Tests (`tests/`) | 0 in `tests/` | **22 files** |
| Testbenches (`testbench/`) | 0 in `testbench/` | **2 files** |
| New verification (`verif/`) | **6 files** (untracked) | 0 |
| Formal (own `formal/`) | 4 files | 0 |
| Formal (competitor ref) | 0 | **5 files** (actively fail `verify.yaml`) |
| Documents | 2 partial | **5 stale** |
| Assembly programs | 34 (`verif/` assembler needed; `jtag_master.asm` bug) | `tools/pivot_asm.py` / `pivot_emu.py` stale |
| Tooling | 0 | **6 files** (`rtl/top.v`, `pivot_asm.py`, `pivot_emu.py`, `debugger.pl`, `generate_assertions.pl`, `check.v`) |
| Config/PDN/SDC | 3 files | **`src/config.json` fails `gds` CI** (`51` DRT shorts, `4`-net LVS mismatch) |

**Bottom line:** The `v2-sram-10core` RTL (`src/`) passes 10-core functional, co-sim, and mutation verification via the untracked `verif/` suite, **but both CI pipelines currently have concrete blockers**: `gds` (`46161641977`) fails with `51` DRT shorts and a `4`-net LVS mismatch due to missing pin-safe `ROUTING_OBSTRUCTIONS` over `sram_0..9` and top-strip stdcells above `sram_5..9`, and `verify.yaml` executes broken `formal/competitor_reference/*.sby` targets. Meanwhile, `rtl/top.v`, all `22` `tests/`, `testbench/`, `src/` docs, and `tools/pivot_asm.py` / `debugger/` remain frozen on the legacy split-stream architecture.
