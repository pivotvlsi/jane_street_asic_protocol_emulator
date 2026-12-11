# Formal Verification Specification & Verification Architecture (`v2-sram-10core`)

This document details the verification methodology for the **10-Core Pipelined SRAM Protocol Emulator ASIC**, covering **SymbiYosys / SVA Formal Verification**, **10-Core Full-Chip System Simulation**, **Cycle-Accurate Differential Co-Simulation**, and **Mutation Testing**.

---

## 1. Formal Verification Architecture

Formal verification proves that hardware safety properties hold across all reachable states and input sequences.

### 1.1 Toolflow & Execution
* **Front-End:** Yosys Formal (`read -formal -sv`), `smtbmc` engine with both `bmc` and `prove` (k-induction) tasks and `multiclock on`
* **SymbiYosys Configs (5 targets in `formal/`):**
  * [`formal/protocol_emulator.sby`](formal/protocol_emulator.sby) (depth `32`) — top-level [`formal/formal_protocol_emulator.sv`](formal/formal_protocol_emulator.sv) (`dvitantri_shodhana` + `fifo`)
  * [`formal/cpu_core.sby`](formal/cpu_core.sby) (depth `24`) — [`formal/formal_cpu_core.sv`](formal/formal_cpu_core.sv) (`cpu_core` + `decoder`)
  * [`formal/decoder.sby`](formal/decoder.sby) (depth `4`) — [`formal/formal_decoder.sv`](formal/formal_decoder.sv) (`decoder`)
  * [`formal/fifo.sby`](formal/fifo.sby) (depth `20`) — [`formal/formal_fifo.sv`](formal/formal_fifo.sv) (`fifo`)
  * [`formal/timer.sby`](formal/timer.sby) (depth `20`) — [`formal/formal_timer.sv`](formal/formal_timer.sv) (`timer`)
* **Dynamic SVA / Cocotb Runners:** [`formal/tb_formal_assertions.v`](formal/tb_formal_assertions.v), [`formal/test_formal_cocotb.py`](formal/test_formal_cocotb.py), and full-chip Cocotb protocol suite [`test/test_cocotb_protocols.py`](test/test_cocotb_protocols.py)

### 1.3 Proof & Assertion Execution Status
| Target / Runner | Mode | Current Status |
| --- | --- | --- |
| `formal/tb_formal_assertions.v` | Dynamic SVA simulation (`iverilog`/`vvp` via `verif/dasha_kendra_pariksha.py`) | **PASS** (included in 10/10 passing suites) |
| `formal/protocol_emulator.sby` | SymbiYosys (`smtbmc`, depth `32`) | **Configured** (`sby` not run in local/CI environment) |
| `formal/cpu_core.sby` | SymbiYosys (`smtbmc`, depth `24`) | **Configured** (`sby` not run in local/CI environment) |
| `formal/decoder.sby` | SymbiYosys (`smtbmc`, depth `4`) | **Configured** (`sby` not run in local/CI environment) |
| `formal/fifo.sby` | SymbiYosys (`smtbmc`, depth `20`) | **Configured** (`sby` not run in local/CI environment) |
| `formal/timer.sby` | SymbiYosys (`smtbmc`, depth `20`) | **Configured** (`sby` not run in local/CI environment) |

### 1.2 Verified Hardware Properties
1. **FIFO Buffer (`src/fifo.v` via `protocol_emulator.sby` & `fifo.sby`):**
   * Mutual exclusion: `!(empty && full)`
   * Depth invariants: `(count == 0) <-> empty`, `(count == DEPTH) <-> full`, `count <= 8`
   * Overflow/underflow protection (`!full` / `!empty` guards preserve count and stored data ordering/integrity)
2. **Two-Wire Debugger (`src/dvitantri_shodhana.v` via `protocol_emulator.sby`):**
   * Selective per-core halt/resume (`virama_sanketa[9:0]`) across Cores `0..9`
   * Non-destructive register/PC readout across `ACC`, `B`, `FLAGS`, `R2`, `R3`, `PC`, `PIN_DIR`, `PIN_OUT`
   * Direction-masked GPIO contention-zero invariant (`सङ्घर्ष_शून्य_परीक्षणम्`)
3. **CPU Core (`src/cpu_core.v` via `cpu_core.sby`):**
   * Reset sets `flush_ex == 1`, `pc` / `pc_ex` stay within `8'hFF`, `mem_we` and `mem_re` are mutually exclusive
   * No memory reads/writes during `flush_ex`, `!run`, or `shodhana_virama`, and post-branch `flush_ex == 1`
4. **Instruction Decoder (`src/decoder.v` via `decoder.sby`):**
   * `is_jump` is strictly boolean and asserted iff `opcode >= 4'hD` (`JMP`, `JMPNZ`, `JMPC`)
5. **16-Bit Countdown Timer (`src/timer.v` via `timer.sby`):**
   * Zero flag asserted after reset and iff `counter == 0`; decrements by `1` per cycle when active, stops at `0` without underflow, and loads `counter[15:8]` on `we_h`

---

## 2. Active Verification Hierarchy Matrix

| Verification Tier | Engine / Framework | Target Coverage | File Path |
| :--- | :--- | :--- | :--- |
| **Formal Proofs (SVA)** | SymbiYosys (`bmc` + `prove`) | Full-chip (`dvitantri_shodhana` + `fifo`) plus standalone `cpu_core`, `decoder`, `fifo`, `timer` proofs | [`formal/protocol_emulator.sby`](formal/protocol_emulator.sby)<br>[`formal/cpu_core.sby`](formal/cpu_core.sby)<br>[`formal/decoder.sby`](formal/decoder.sby)<br>[`formal/fifo.sby`](formal/fifo.sby)<br>[`formal/timer.sby`](formal/timer.sby) |
| **Full-Chip 10-Core Simulation** | Python + Icarus Verilog (`iverilog`) | 9 `verif/tb_*.v` full-chip suites (10-core simultaneous, upper-core edge cases, ISA/CRC/timer/I2C, CAN+SWD+JTAG, SPI Modes 1/2/3+I2C Slave, 1-Wire+PS/2+MIDI, WS2812+Servo+IR, LIN+HDLC+DShot, USB LS+CRC) + `formal/tb_formal_assertions.v` (10 suites total) | [`verif/dasha_kendra_pariksha.py`](verif/dasha_kendra_pariksha.py)<br>`verif/tb_*.v`<br>[`formal/tb_formal_assertions.v`](formal/tb_formal_assertions.v) |
| **Differential Golden Model** | `GoldenCoreV2` vs `iverilog` | `20` seeds × `500` cycles = `10,000` cycle-accurate comparisons (`PC`, `ACC`, `B`, `FLAGS`, `pin_out`, `pin_dir`, `TX_FIFO`) | [`verif/golden_model.py`](verif/golden_model.py)<br>[`verif/tb_diff_cosim.v`](verif/tb_diff_cosim.v) |
| **Cocotb Suites** | Cocotb + pytest | Formal FIFO/debug invariants + 5 full-chip protocol tests (UART/shared pipeline, pin loopback, CRC-16/IBM, JTAG reset, Manchester) | [`formal/test_formal_cocotb.py`](formal/test_formal_cocotb.py)<br>[`test/test_cocotb_protocols.py`](test/test_cocotb_protocols.py) |
| **Mutation / Fault Injection** | Automated Mutator | 10 injected RTL faults in `fifo.v` and `cpu_core.v` (`10/10` killed) | [`verif/run_mutations.py`](verif/run_mutations.py) |
| **Regression Gate** | Python Orchestrator | Config/SDC checks + 10-suite `dasha_kendra_pariksha.py` run | [`regress/run_regression.py`](regress/run_regression.py) |

---

## 3. How to Run Verification

### Continuous Integration (`.github/workflows/verify.yaml`)
- Job `differential-and-mutation`: runs `regress/run_regression.py`, `verif/golden_model.py --seeds 20`, and `verif/run_mutations.py`.
- Job `formal-proofs`: runs `sby -f protocol_emulator.sby` inside `formal/` using `hdlc/formal:all`.

### Local Commands
```bash
# Full v2 regression (all 10 dasha_kendra_pariksha suites + config/SDC checks)
python regress/run_regression.py

# 10,000-cycle differential co-simulation (verif/tb_diff_cosim.v)
python verif/golden_model.py --seeds 20

# 10-mutant fault-injection campaign
python verif/run_mutations.py

# Cocotb full-chip protocol tests & formal invariant checks
pytest test/test_cocotb_protocols.py
pytest formal/test_formal_cocotb.py

# Formal SVA (all 5 targets; requires OSS CAD Suite)
cd formal
sby -f protocol_emulator.sby
sby -f cpu_core.sby
sby -f decoder.sby
sby -f fifo.sby
sby -f timer.sby
```
