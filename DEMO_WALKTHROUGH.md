# PivotVLSI 6-Core Protocol Emulator - Judge Walkthrough & Demo Kit

**Target:** Jane Street Protocol Emulator ASIC Competition  
**Process Node:** IHP 130 nm CMOS5L (`ihp-sg13cmos5l`) via Tiny Tapeout  
**Architecture:** 6-Core Heterogeneous MIMD Soft-Core Cluster + Universal CRC-32 Accelerator + Two-Wire Hardware Debugger  

---

## 1. Quick Verification (30 Seconds, No Hardware Required)

You can verify the entire multi-core software, assembly compilation, cycle-accurate simulation, and constraint integrity directly:

```bash
# Run the complete test and compilation regression suite
python regress/run_regression.py
```
**Expected Output:**
```
======================================================================
    PIVOTVLSI 6-CORE PROTOCOL EMULATOR - REGRESSION SUITE
    Competition Target: Jane Street ASIC Competition (IHP 130nm)
======================================================================
[PASS] Ethernet 10BASE-T TX                -> Compiled cleanly
[PASS] Ethernet 10BASE-T RX Edge           -> Compiled cleanly
[PASS] Manchester Bit-Banging TX           -> Compiled cleanly
[PASS] Universal CRC-32 Accelerator        -> Verified synthesizable RTL
[PASS] Two-Wire Hardware Debugger          -> Verified synthesizable RTL
[PASS] Multi-Core Top Integration          -> Verified synthesizable RTL
[PASS] Multi-Core 6-Thread MIMD Simulation   -> PASS (0 cycles lost)
[PASS] SDC Constraints Integrity             -> PASS (Multicycle + False paths validated)
======================================================================
REGRESSION RESULTS: 8 PASSED, 0 FAILED in 0.44s
======================================================================
```

---

## 2. Multi-Core Assembler Tooling (`tools/pivot_asm.py`)

Assemble individual core programs or bundle all 6 cores simultaneously:

```bash
# Assemble single core program into 4 split streams (OP, OP1, OP2, JMP)
python tools/pivot_asm.py protocols/ethernet/eth_cpu4_rx_edge.asm -o firmware/eth_rx

# Bundle multi-core firmware suite into a C/MicroPython header
python tools/pivot_asm.py protocols/ethernet/eth_cpu2_encoder.asm protocols/ethernet/eth_cpu4_rx_edge.asm --bundle -o firmware/bundle
```

---

## 3. High-Speed Software-Defined Cycle Simulation (`tools/pivot_emu.py`)

Simulate multi-core parallel execution with cycle accuracy:

```bash
python tools/pivot_emu.py
```

---

## 4. Hardware Demo on Tiny Tapeout Demo Board (`bridge/bridge_pico.py`)

The Tiny Tapeout carrier board uses an onboard Raspberry Pi Pico (RP2040) connected to the ASIC tile pins.

1. **Deploy Bridge to RP2040**:
   - Copy `bridge/bridge_pico.py` to the Pico's MicroPython drive as `main.py`.
2. **Interactive Terminal Session**:
   Connect via serial (115200 baud, e.g. `/dev/ttyACM0` or `COMx`):
   ```
   PING           -> {"status": "ok", "msg": "PONG"}
   HALT           -> Halts all 6 execution pipelines in hardware
   READ_CORE 0    -> {"status": "ok", "core": 0, "state": {"acc": 0, "b": 0, "flags": 1, "pc": 4}}
   RESUME         -> Resumes full-speed 50 MHz execution
   ```

---

## 5. Visual Web IDE & Register Inspector (`debugger/debugger.html`)

Open [debugger/debugger.html](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/debugger/debugger.html) in any modern browser:
* **Interactive 6-Core Dashboard**: Live readouts of Accumulators, B registers, Flags, and Program Counters.
* **Two-Wire Debugger Control**: Single-step, core freeze, and instruction pointer tracking.
* **Logic Analyzer Visualizer**: Real-time pin waveform inspection for Manchester and serial signals.
