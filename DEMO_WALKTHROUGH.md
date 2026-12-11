# PivotVLSI 10-Core Protocol Emulator - Judge Walkthrough & Demo Kit

**Target:** Jane Street Protocol Emulator ASIC Competition  
**Process Node:** IHP 130 nm CMOS5L (`ihp-sg13cmos5l`) via Tiny Tapeout  
**Architecture:** 10-Core Pipelined SRAM Cluster (`10 x 256x16` SRAM) + Universal CRC-32 Accelerator + Two-Wire Hardware Debugger

---

## 1. Quick Verification (No Hardware Required)

Ensure `python3` and Icarus Verilog (`iverilog`, `vvp`) are installed, then run the full v2 regression, differential golden model, and mutation suites:

```bash
python regress/run_regression.py
python verif/dasha_kendra_pariksha.py
python verif/golden_model.py --seeds 20
python verif/run_mutations.py
pytest test/test_cocotb_protocols.py
```

**Expected Summary:**
* `regress/run_regression.py`: **9 PASSED, 0 FAILED** (6 RTL source checks, `src/config.json` floorplan obstruction check, `src/custom.sdc` constraint check, and `verif/dasha_kendra_pariksha.py` **10/10** full-chip + formal assertion suites)
* `verif/dasha_kendra_pariksha.py`: **10/10 suites PASSED** (9 `verif/tb_*.v` multi-protocol & edge-case testbenches + `formal/tb_formal_assertions.v`)
* `verif/golden_model.py --seeds 20`: **20 seeds, 10000 cycle-accurate comparisons, 0 mismatches**
* `verif/run_mutations.py`: **10/10 mutants killed (100%)**
* `test/test_cocotb_protocols.py`: **5 Cocotb protocol tests** covering inter-core UART/shared-reg pipeline, `uio[3:0]` <-> `uio[7:4]` loopback, SPI-configured CRC-16/IBM, JTAG Test-Logic-Reset, and Manchester encoding

---

## 2. Formal SVA Verification

Run all 5 SymbiYosys formal targets in `formal/` (requires OSS CAD Suite `sby`):
```bash
cd formal
sby -f protocol_emulator.sby
sby -f cpu_core.sby
sby -f decoder.sby
sby -f fifo.sby
sby -f timer.sby
```

Run Cocotb formal invariant tests (`formal/test_formal_cocotb.py`):
```bash
pytest formal/test_formal_cocotb.py
```

---

## 3. Hardware Demo on Tiny Tapeout Demo Board (`bridge/bridge_pico.py`)

> **Legacy Bridge Note:** [`bridge/bridge_pico.py`](bridge/bridge_pico.py) currently targets the **legacy 6-core / 8-bit debug protocol** (`0x80 | mask` halt, `0x00` resume, `0x40 | core_id` 4-byte register read, and 4-bit stream-type SPI headers). The current **10-core v2 RTL** instead uses **16-bit two-wire debug frames** ([`src/dvitantri_shodhana.v`](src/dvitantri_shodhana.v): `[15:14]=cmd`, `[13:10]=core_id 0..9`, `[9:6]=reg_addr`, `[0]=halt/resume`) and the **10-core SPI command map** ([`src/spi_slave.v`](src/spi_slave.v): `0x00..0x09` 16-bit SRAM load, `0x10..0x19` RX FIFO push, `0x20..0x29` TX FIFO pop, `0x60..0x6F` CRC config). Keep this protocol difference in mind if adapting the Pico bridge for silicon bring-up.

The Tiny Tapeout carrier board pairs an RP2040 / Raspberry Pi Pico with the ASIC pins (`ui_in[3:0]`, `uo_out[7,1,0]`, `uio[7:0]`):

1. Deploy [`bridge/bridge_pico.py`](bridge/bridge_pico.py) to the Pico MicroPython filesystem as `main.py` (update to 16-bit debug frames / v2 SPI commands for 10-core hardware).
2. Connect over USB CDC serial (115200 baud) to run live debug commands (`PING`, `HALT`, `READ_CORE <id>`, `RESUME`) over the two-wire debug interface (`ui_in[3]`, `ui_in[2]`, `uo_out[7]`).

---

## 4. Physical Design Artifact Inspection

CI layout logs and extracted views from the latest passing run [`47972773408`](https://github.com/pivotvlsi/jane_street_asic_protocol_emulator/actions/runs/47972773408) can be downloaded from GitHub Actions artifacts. All precheck, DRC, and LVS checks pass clean.
