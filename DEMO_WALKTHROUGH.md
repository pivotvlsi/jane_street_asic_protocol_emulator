# PivotVLSI 10-Core Protocol Emulator - Judge Walkthrough & Demo Kit

**Target:** Jane Street Protocol Emulator ASIC Competition  
**Process Node:** IHP 130 nm CMOS5L (`ihp-sg13cmos5l`) via Tiny Tapeout  
**Architecture:** 10-Core Pipelined SRAM Cluster (`10 x 256x16` SRAM) + Universal CRC-32 Accelerator + Two-Wire Hardware Debugger

---

## 1. Quick Verification (No Hardware Required)

Ensure `python3` and Icarus Verilog (`iverilog`, `vvp`) are installed, then run the full v2 regression, differential golden model, and mutation suites:

```bash
python regress/run_regression.py
python verif/golden_model.py --seeds 20
python verif/run_mutations.py
```

**Expected Summary:**
* `regress/run_regression.py`: **9 PASSED, 0 FAILED** (RTL & floorplan checks, SDC constraint check, `10CORE_SIMULTANEOUS_PASS`, `UPPER_4_CORES_EDGE_CASES_PASS`)
* `verif/golden_model.py --seeds 20`: **20 seeds, 10000 cycle-accurate comparisons, 0 mismatches**
* `verif/run_mutations.py`: **10/10 mutants killed (100%)**

---

## 2. Formal SVA Verification

Run SymbiYosys formal proofs (requires OSS CAD Suite `sby`):
```bash
cd formal
sby -f protocol_emulator.sby
```

Run Cocotb formal invariant tests (`formal/test_formal_cocotb.py`):
```bash
pytest formal/test_formal_cocotb.py
```

---

## 3. Hardware Demo on Tiny Tapeout Demo Board (`bridge/bridge_pico.py`)

The Tiny Tapeout carrier board pairs an RP2040 / Raspberry Pi Pico with the ASIC pins (`ui_in[3:0]`, `uo_out[7,1,0]`, `uio[7:0]`):

1. Deploy [`bridge/bridge_pico.py`](bridge/bridge_pico.py) to the Pico MicroPython filesystem as `main.py`.
2. Connect over USB CDC serial (115200 baud) to run live debug commands (`PING`, `HALT`, `READ_CORE <id>`, `RESUME`) over the two-wire debug frame (`ui_in[3]`, `ui_in[2]`, `uo_out[7]`).

---

## 4. Physical Design Artifact Inspection

CI layout logs and extracted views from the latest passing run [`47972773408`](https://github.com/pivotvlsi/jane_street_asic_protocol_emulator/actions/runs/47972773408) can be downloaded from GitHub Actions artifacts. All precheck, DRC, and LVS checks pass clean.
