# Formal Verification Specification & Verification Architecture (`v2-sram-10core`)

This document details the verification methodology for the **10-Core Pipelined SRAM Protocol Emulator ASIC**, covering **SymbiYosys / SVA Formal Verification**, **10-Core Full-Chip System Simulation**, **Cycle-Accurate Differential Co-Simulation**, and **Mutation Testing**.

---

## 1. Formal Verification Architecture

Formal verification proves that hardware safety properties hold across all reachable states and input sequences.

### 1.1 Toolflow & Execution
* **Front-End:** Yosys Formal (`read -formal -sv`)
* **SymbiYosys Config:** [`formal/protocol_emulator.sby`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/protocol_emulator.sby)
* **Formal Harness Module:** [`formal/formal_protocol_emulator.sv`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/formal_protocol_emulator.sv)
* **Dynamic SVA / Cocotb Runners:** [`formal/tb_formal_assertions.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/tb_formal_assertions.v) and [`formal/test_formal_cocotb.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/test_formal_cocotb.py)

### 1.2 Verified Hardware Properties
1. **FIFO Buffer (`src/fifo.v`):**
   * Mutual exclusion: `!(empty && full)`
   * Depth invariants: `(count == 0) <-> empty`, `(count == DEPTH) <-> full`
   * Overflow/underflow protection (`!full` / `!empty` guards preserve stored data integrity)
2. **Two-Wire Debugger (`src/dvitantri_shodhana.v`):**
   * Selective per-core halt/resume (`virama_sanketa[9:0]`) across Cores `0..9`
   * Non-destructive register/PC readout across `ACC`, `B`, `FLAGS`, `R2`, `R3`, `PC`, `PIN_DIR`, `PIN_OUT`
   * Direction-masked GPIO contention-zero invariant (`सङ्घर्ष_शून्य_परीक्षणम्`)

---

## 2. Active Verification Hierarchy Matrix

| Verification Tier | Engine / Framework | Target Coverage | File Path |
| :--- | :--- | :--- | :--- |
| **Formal Proofs (SVA)** | SymbiYosys + `formal/` | FIFO invariants, 10-core debug controller safety, pin non-contention | [`formal/protocol_emulator.sby`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/protocol_emulator.sby)<br>[`formal/formal_protocol_emulator.sv`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/formal_protocol_emulator.sv) |
| **Full-Chip 10-Core Simulation** | Python + Icarus Verilog (`iverilog`) | Simultaneous 10-core SPI, MIMD, UART, Manchester, Timer, CRC-32, Shared regs, `uio[3:0]`/`uio[7:4]`, Overrun flag, Two-Wire Debug | [`verif/dasha_kendra_pariksha.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/dasha_kendra_pariksha.py)<br>[`verif/tb_10core_simultaneous.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/tb_10core_simultaneous.v)<br>[`verif/tb_upper_cores_edge_cases.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/tb_upper_cores_edge_cases.v) |
| **Differential Golden Model** | `GoldenCoreV2` vs `iverilog` | `20` seeds × `500` cycles = `10,000` cycle-accurate comparisons (`PC`, `ACC`, `B`, `FLAGS`, `pin_out`, `pin_dir`, `TX_FIFO`) | [`verif/golden_model.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/golden_model.py)<br>[`verif/tb_diff_cosim.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/tb_diff_cosim.v) |
| **Mutation / Fault Injection** | Automated Mutator | 10 injected RTL faults in `fifo.v` and `cpu_core.v` (`10/10` killed) | [`verif/run_mutations.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/run_mutations.py) |
| **Regression Gate** | Python Orchestrator | Config/SDC checks + 10-core full-chip suite | [`regress/run_regression.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/regress/run_regression.py) |

---

## 3. How to Run Verification

### Continuous Integration (`.github/workflows/verify.yaml`)
- Job `differential-and-mutation`: runs `regress/run_regression.py`, `verif/golden_model.py --seeds 20`, and `verif/run_mutations.py`.
- Job `formal-proofs`: runs `sby -f protocol_emulator.sby` inside `formal/` using `hdlc/formal:all`.

### Local Commands
```bash
# Full v2 regression + 10-core tests
python regress/run_regression.py

# 10,000-cycle differential co-simulation
python verif/golden_model.py --seeds 20

# 10-mutant fault-injection campaign
python verif/run_mutations.py

# Formal SVA (requires OSS CAD Suite)
cd formal && sby -f protocol_emulator.sby
```
