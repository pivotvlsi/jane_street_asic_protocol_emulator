# Verification Suite Guide (`v2-sram-10core`)

The v2 verification suite validates the **10-Core Pipelined SRAM Protocol Emulator** ([`src/tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v)) using Icarus Verilog, a cycle-accurate Python golden model, mutation fault injection, and SymbiYosys formal verification.

---

## Prerequisites
* **Python 3**
* **Icarus Verilog (`iverilog` & `vvp`)**
* **SymbiYosys (`sby`) / pytest** *(optional, for `formal/`)*

---

## 1. Master Regression & 10-Core Full-Chip Suite

Run the complete local & CI gate:
```bash
python regress/run_regression.py
```

Or invoke the 10-core testbench orchestrator directly:
```bash
python verif/dasha_kendra_pariksha.py
```

This builds v2 16-bit machine code using `द्वितीय_संस्करण_संयोजक` and simulates two full-chip testbenches against [`verif/RM_IHPSG13_1P_256x16_c2_bm_bist_sim.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/RM_IHPSG13_1P_256x16_c2_bm_bist_sim.v):
1. **[`verif/tb_10core_simultaneous.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/tb_10core_simultaneous.v):** Exercises all 10 cores simultaneously across both pin domains (`uio[3:0]` and `uio[7:4]`), including SPI Master (`Core 0`), async UART RX/TX, Manchester TX, hardware timer delays, `SHARED_0..3` handshaking, hardware CRC-32 (`Core 5`), and two-wire debug halt/resume/register inspection.
2. **[`verif/tb_upper_cores_edge_cases.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/tb_upper_cores_edge_cases.v):** Validates Core `6..9` FIFO isolation, invalid SPI core ID rejection (`0x0A..0x0F`, `0x1A..0x1F`, `0x2A..0x2F`), `uio[3:0]`/`uio[7:4]` bus isolation, `Core 9 > ... > Core 0` shared-register priority, TX FIFO overrun latching/clearing (`FLAGS[6]`), and dynamic SPI CRC-16-CCITT preload.

---

## 2. Differential Golden Model (`verif/golden_model.py`)

Compares `cpu_core.v` + `fifo.v` + `timer.v` (`verif/tb_diff_cosim.v`) cycle-by-cycle against the independent `GoldenCoreV2` Python model across random instruction streams (`ADD`, `SUB`, `AND`, `XOR`, `SHR`, `SHL`, `NOP`, `LOADIB`, `SET0/1`, `LOADI`, `LOAD`, `STORE`, `JMP`, `JMPNZ`, `JMPC`) including branch flush bubbles and FIFO stall skid buffering:

```bash
python verif/golden_model.py --seeds 20
```

---

## 3. Mutation / Broken-Design Campaign (`verif/run_mutations.py`)

Injects 10 realistic RTL faults into temporary copies of [`src/fifo.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/fifo.v) and [`src/cpu_core.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/cpu_core.v) and confirms every mutant is caught (`10/10 killed`):

```bash
python verif/run_mutations.py
```

---

## 4. Formal Verification (`formal/`)

Defined in [`formal/protocol_emulator.sby`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/protocol_emulator.sby), [`formal/formal_protocol_emulator.sv`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/formal_protocol_emulator.sv), [`formal/tb_formal_assertions.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/tb_formal_assertions.v), and [`formal/test_formal_cocotb.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/test_formal_cocotb.py):

```bash
cd formal && sby -f protocol_emulator.sby
```
