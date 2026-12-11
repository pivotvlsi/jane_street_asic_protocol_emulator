# Verification Scenarios — 10-Core Protocol Emulator (`v2-sram-10core`)

## Architecture Under Test

- **Target:** IHP SG13CMOS5L 130nm, 50 MHz (20 ns clock)
- **Design:** 10-core 2-stage IF/EX pipelined 8-bit accumulator CPU
- **Memory:** 10× RM_IHPSG13_1P_256x16_c2_bm_bist SRAMs (256×16-bit each)
- **IO:** TinyTapeout interface (`ui_in[7:0]`, `uo_out[7:0]`, `uio[7:0]`)
- **Pin Domains:** Core 0–5 → `uio[3:0]`, Core 6–9 → `uio[7:4]`

---

## 1. Full-Chip 10-Core Simultaneous Multi-Protocol Test

**File:** `verif/tb_10core_simultaneous.v`
**Pass Flag:** `10CORE_SIMULTANEOUS_PASS`

Runs all 10 CPUs concurrently with distinct firmware, exercising every protocol and peripheral simultaneously.

### Scenario 1.1 — Core 0: SPI Master Mode 0 (Full-Duplex)
- Bit-banged SPI master on `uio[3:0]` (CS_N, SCLK, MOSI, MISO)
- 2 transactions: TX `0xA7`/`0x39`, RX (from external slave BFM) `0x5E`/`0xC4`
- Verifies MOSI data captured by slave BFM and MISO data in Core 0 TX_FIFO

### Scenario 1.2 — Cores 1→2→3→4: 4-Stage MIMD Shared-Register Pipeline
- Core 1: `SHARED_0 + 0x11 → SHARED_1`
- Core 2: `SHARED_1 ^ 0x55 → SHARED_2`
- Core 3: `SHARED_2 + 0x22 → SHARED_3` (with timer delay)
- Core 4: `SHARED_3 ^ 0x0F → TX_FIFO`
- Expected pipeline output: `0x53`, `0xAD` (computed from MISO bytes `0x5E`, `0xC4`)
- Validates inter-core shared register handshake with valid-flag synchronization

### Scenario 1.3 — Core 5: Timer + ALU Co-Processor
- Receives RX_FIFO data, computes `(input ^ 0xA5) + 0x0D` with timer stall
- Input `0x42` → output `0xF4`; input `0x19` → output `0xC9`
- Verifies timer stall/zero-wait behavior and ALU XOR+ADD chain

### Scenario 1.4 — Core 6: UART 8N1 TX on `uio[4]`
- Bit-banged UART transmitter (640 ns/bit)
- Sends 3 bytes: `0x4A` ('J'), `0x53` ('S'), `0x36` ('6')
- External UART RX monitor verifies START bit, 8 data bits (LSB-first), STOP bit
- Validates bit timing and idle-high between frames

### Scenario 1.5 — Core 7: Manchester TX on `uio[5]`
- IEEE 802.3 phase encoding (460 ns 1st half, 450 ns 2nd half)
- Sends 2 bytes: `0xA6`, `0xC3` (MSB-first)
- External Manchester RX monitor verifies phase transition on every bit
- Each completed byte produces `0xAA` acknowledgment in TX_FIFO

### Scenario 1.6 — Core 8: Async Serial UART 8N1 RX on `uio[6]`
- Software UART receiver (640 ns/bit, pin polling + timer half-bit centering)
- External driver sends `0xD5`, `0x3A`
- Decoded bytes verified via Core 8 TX_FIFO readback

### Scenario 1.7 — Core 9: Open-Drain Pulse + Universal CRC-16-IBM
- Open-drain pulse on `uio[7]` (oe=1 → pin_out=0 pull-low; oe=0 → external pull-up)
- CRC-16-IBM computation: `CRC16(0x31) = 0x947E`, `CRC16(0xA5) = 0x3B7F`
- Verifies 2 pull-low pulses and 4-byte CRC remainder in TX_FIFO

### Scenario 1.8 — Mid-Run Two-Wire Debug Halt/Inspect/Resume (Core 6)
- After Core 6 transmits first UART byte, debug controller halts Core 6
- Confirms `dbg_halt[6] == 1` while Cores 0, 7 remain unhalted
- Streams Wave 2 traffic to other cores while Core 6 is halted
- Reads Core 6 `PIN_DIR` register via debug `READ_REG` command (expects `4'h1`)
- Resumes Core 6 → remaining UART bytes ('S', '6') transmitted correctly
- Validates debug isolation: halting one core does not disturb the other 9

### Scenario 1.9 — Global Interrupt Deassert
- After all 10 TX FIFOs are drained, `uo_out[1]` (global IRQ) must deassert to 0

---

## 2. Upper 4-Core Edge Cases (Core 6–9)

**File:** `verif/tb_upper_cores_edge_cases.v`
**Pass Flag:** `UPPER_4_CORES_EDGE_CASES_PASS`

### Scenario 2.1 — 10-Core FIFO Isolation + Invalid Core ID Rejection
- All 10 cores run: `LOAD RX_FIFO → LOADIB 0x10 → ADD → STORE TX_FIFO → JMP 0`
- Each core receives distinct byte `(0x30 + k)`, expected output `(0x40 + k)`
- SPI writes to invalid core IDs (0x0A, 0x1A–0x1F) must be silently rejected
- Global IRQ must not fire from invalid writes
- Global IRQ must assert when TX FIFOs are non-empty, deassert after drain

### Scenario 2.2 — Pin Domain Separation (`uio[3:0]` vs `uio[7:4]`)
- Core 1 drives `uio[3:0]`: `pin_out=0x3`, `pin_dir=0x5`
- Cores 6–9 drive `uio[7:4]`: each sets one bit (SET1 0/1/2/3)
- Expected: `uio_oe = 0xF5`, `uio_out = 0xF1`
- Core 1 reads `PIN_STATE` = `0x05`; Cores 6–9 read `PIN_STATE` = `0x0A`
- Validates strict 4-bit domain isolation between lower and upper pin groups

### Scenario 2.3 — Two-Wire Debug on Core 6–9
- Reads B, R2, R3 registers via debug `READ_REG` for each of Cores 6–9
- Expected values: `B=0xB6..0xB9`, `R2=0x26..0x29`, `R3=0x36..0x39`
- `READ_PC` on each core: expects `0x0A` or `0x0B` (spin loop address)
- **Out-of-range CoreID clamp:** CoreID=12 reads Core 9's B register (`0xB9`)

### Scenario 2.4 — Shared Register Concurrent Access Bounds
- Cores 6–9 each write distinct value (`0x96..0x99`) to `SHARED_0` in tight loops
- Core 0 reads `SHARED_0` via TX_FIFO
- Result must be in range `0x96..0x99` (no corruption or X propagation from overlapping writes across cores)
- Deterministic exact same-cycle priority (`Core 9 > 8 > 7 > 6`) is separately proven via barrier sync in Scenario 3.5

### Scenario 2.5 — TX FIFO Overrun Flag (FLAGS[6]) Set & Auto-Clear
- Core 8 pushes 9 values into 8-deep TX FIFO (9th stalls until host pops 1)
- After stall release, first `FLAGS` read: bit 6 must be `1` (overrun occurred)
- Second `FLAGS` read: bit 6 must be `0` (auto-cleared on read)

### Scenario 2.6 — Dynamic SPI CRC-16-CCITT Preload
- CRC engine configured via SPI registers `0x60..0x6E`: poly=`0x1021`, seed=`0xFFFF`, no reflection
- Core 9 computes `CRC16-CCITT('1')` = `0xC782`
- Validates runtime-configurable polynomial/seed/xor-out/reflection

---

## 3. ISA / CRC / Timer / I2C Extended Protocol Test

**File:** `verif/tb_isa_crc_timer_i2c_cases.v`
**Pass Flag:** `ISA_CRC_TIMER_I2C_PASS`

Directed tests covering ISA corner cases, 16-bit timer, I2C protocol, debug register readback, shared-register same-cycle priority, and multi-byte CRC with configurable XOR-out/reflection.

### Scenario 3.1 — Full ISA Arithmetic/Logic & Flag Tests (Core 2)
- Exercises: SUB (with borrow), SHL (carry out), SHR (carry/zero), AND, XOR, JMPC, JMPNZ, FLAGS read
- Expected TX FIFO sequence: `0xFE`, `0x02`, `0x00`, `0x03`, `0x50`, `0xAA`
- Validates all ALU flag transitions and conditional branch behavior

### Scenario 3.2 — 16-bit Timer (>255 cycles) + RX FIFO Empty Stall/Wakeup
- **Core 3:** Programs 16-bit timer with value `0x0110` (272 cycles), writes sentinel `0xA1` to TX_FIFO after timer expires
  - **Write order constraint (`src/timer.v`):** `TIMER_L` (`0x7`) must be written before `TIMER_H` (`0x8`), because `we_l` zeroes `count[15:8]` whereas `we_h` preserves `count[7:0]`
- **Core 4:** Stalls on empty RX_FIFO, verifies `uo_out[1]` (IRQ) stays low during stall
- Host injects `0x5B` via SPI → Core 4 wakes, computes `0x5B ^ 0xFF = 0xA4`
- Validates 16-bit timer countdown and RX_FIFO stall-then-wakeup behavior
- Measures actual cycle count (must be ≥ 265 cycles; observed 276 cycles)

### Scenario 3.3 — Bit-Banged Open-Drain I2C Master (Core 0) + Slave ACK Responder
- Core 0 generates I2C START condition (SDA falling while SCL high) on `uio[1:0]`
- Transmits address byte `0xA0` MSB-first with open-drain pin control
- External I2C slave BFM monitors START, captures 8 bits, drives ACK (SDA low) for address `0xA0`
- Core 0 reads ACK bit via PIN_STATE, stores result `0xAC` (ACK detected) in TX_FIFO
- Core 0 generates STOP condition (SDA rising while SCL high)
- Validates: START/STOP detection, 8-bit MSB-first transmission, slave ACK response, open-drain bus contention

### Scenario 3.4 — Full Two-Wire Debug Register File & PC Readback (Core 7)
- Programs Core 7 with known register values: ACC=`0x7A`, B=`0x7B`, R2=`0x22`, R3=`0x33`, FLAGS=`0x02` (C=1, Z=0), PIN_DIR=`0x05`, PIN_OUT=`0x03`
- **Live PC read** while running (before halt): expects PC=`0x10` or `0x11` (spin loop)
- **Halted PC read**: expects PC=`0x00` (reset on halt)
- Reads all 7 debug registers via READ_REG command and verifies exact values
- Validates complete two-wire debug register file access

### Scenario 3.5 — Exact Same-Cycle SHARED_0 Priority (Barrier Synchronization)
- Cores 6–9 all stall on `LOAD SHARED_1` (barrier)
- Core 5 writes `SHARED_1` after 60-cycle timer → releases all 4 cores on the exact same clock edge
- Each core writes distinct value (`0x96..0x99`) to `SHARED_0` on its first post-barrier EX cycle
- **Hardware monitor** counts cycles where all 4 cores simultaneously assert `mem_we` to address `0x9` — expects exactly 1 such cycle
- Core 5 reads `SHARED_0` → expects `0x99` (Core 9 wins by priority)
- Validates true same-cycle contention and last-write-wins arbitration

### Scenario 3.6 — Multi-Byte CRC with Configurable XOR-out & Reflection
- **Subtest 6A: CRC-8** — poly=`0x07`, seed=`0x00`, xor_out=`0x55`, no reflection (`ref_in=0, ref_out=0`)
  - Input: `"12"` (`0x31`, `0x32`), expected slice-0 result: `0x27`
  - **RTL notes (`src/sarvatrika_chakriya_punaravritti.v`):** `vistara_panjika` is 5-bit (`[4:0]`, valid widths `1..31`); when `ref_out=0`, upper slices `[31:width]` retain unmasked shift leftovers, so callers read only bytes `< width/8`
- **Subtest 6B: CRC-16** — poly=`0x8005`, seed=`0x1234`, xor_out=`0x5A3C`, `ref_in=1, ref_out=1`
  - Input: `"12"` (`0x31`, `0x32`), expected result: `0xA4F9` (`lo=0xF9`, `hi=0xA4`)
- Validates multi-byte accumulation, XOR-out post-processing, and input/output bit reflection

---

## 4. CAN + SWD + JTAG Simultaneous Multi-Protocol Test

**File:** `verif/tb_can_swd_jtag_simultaneous.v`
**Pass Flag:** `CAN_SWD_JTAG_SIMULTANEOUS_PASS`

Runs all 4 protocol stacks simultaneously across disjoint pins on both `uio[3:0]` and `uio[7:4]` and exclusive `SHARED_0..3` scratch registers (no pin or shared-register contention).

### Scenario 4.1 — Core 0: CAN 2.0A TX with 5-bit Stuffing (`uio[0]`, `SHARED_0`)
- Drives CAN bus wire (`uio[0]`) with SOF, 8 data bits MSB-first, and automatic 5-bit complement bit-stuffing
- Transmits `0xA7` followed by `0xF8` (5 consecutive `'1'` bits triggering mandatory `'0'` stuff bit)

### Scenario 4.2 — Core 1: CAN 2.0A RX Sampler + Unstuffing (`uio[1]`, `SHARED_1`)
- Armed in `wait_sof` before Core 0 asserts SOF, receives external loopback on `uio[1]`
- Detects SOF, unstuffs 5-bit runs, pushes decoded bytes to `CRC_DATA` and `TX_FIFO`
- Expected in Core 1 `TX_FIFO`: `0xA7`, then `0xF8`

### Scenario 4.3 — Core 2: ARM SWD Master + Target BFM (`uio[3:2]`, `SHARED_2`)
- Drives `SWCLK` (`uio[2]`) and bidirectional `SWDIO` (`uio[3]` turnaround from out → in)
- Sends 8-bit request header `0xA5` LSB-first; external SWD Target BFM verifies `0xA5` and drives 3-bit `OK` ACK (`3'b001`)
- Expected in Core 2 `TX_FIFO`: `0x01`

### Scenario 4.4 — Core 9: JTAG TAP Master + Target FSM BFM (`uio[7:4]`, `SHARED_3`)
- Drives `TCK` (`uio[4]`), `TMS` (`uio[5]`), `TDI` (`uio[6]`), samples `TDO` (`uio[7]`)
- Executes 5× `TMS=1` Test-Logic-Reset → `Run-Test/Idle` → `Shift-IR`, shifts `0xC3` onto `TDI` while JTAG Target FSM shifts `0x5A` onto `TDO`, then exits through `Update-IR`
- Target BFM verifies `0xC3` captured in `Shift-IR`; expected in Core 9 `TX_FIFO`: `0x5A`

### Scenario 4.5 — Concurrency Verification
- All 4 cores (`0, 1, 2, 9`) execute simultaneously (`dbg_halt` stays `0`)
- Zero pin overlap (`uio[0]`, `uio[1]`, `uio[3:2]`, `uio[7:4]`) and zero `SHARED_0..3` contention

---

## 5. SPI Modes 1/2/3 + I2C Slave Simultaneous Cross-Domain Test

**File:** `verif/tb_spi_modes_i2c_slave_simultaneous.v`
**Pass Flag:** `SPI_MODES_I2C_SLAVE_SIMULTANEOUS_PASS`

Exercises SPI Modes 1, 2, and 3 with real CPOL/CPHA edge-checked slave BFMs alongside an I2C Slave Receiver with hardware ACK across `uio[3:0]` and `uio[7:4]` in two simultaneous cross-domain waves.

### Scenario 5.1 — Core 0 (Wave 1, `uio[3:0]`, `SHARED_0`): SPI Master Mode 1 (`CPOL=0, CPHA=1`)
- Verifies idle `SCK == 0` on `CS` falling edge; shifts MOSI (`0x5A`) on rising edge, samples slave MISO (`0xE3`) on trailing falling edge
- Releases `PIN_DIR=0x00` on completion so `uio[3:0]` is clean for Wave 2
- BFM verifies captured `MOSI=0x5A`; expected RX in Core 0 `TX_FIFO`: `0xE3`

### Scenario 5.2 — Core 6 (Wave 1, `uio[5:4]`): I2C Slave Receiver + ACK
- Runs concurrently with Core 0 Mode 1 on `uio[5:4]` (`SDA=uio[4]`, `SCL=uio[5]`)
- Detects START (`SDA=0, SCL=1`), samples 8 bits MSB-first on `SCL` rising edges, pulls `SDA` low during the 9th clock for hardware `ACK` (verified by I2C Master BFM), then enters idle spin after STOP
- External Master BFM sends `0xB4`; expected in Core 6 `TX_FIFO`: `0xB4`

### Scenario 5.3 — Core 1 (Wave 2, `uio[3:0]`, `SHARED_1`): SPI Master Mode 2 (`CPOL=1, CPHA=0`)
- Verifies idle `SCK == 1` on `CS` falling edge; sets up MOSI (`0xC3`) before leading falling edge and samples slave MISO (`0x3C`) on leading falling edge
- BFM verifies captured `MOSI=0xC3`; expected RX in Core 1 `TX_FIFO`: `0x3C`

### Scenario 5.4 — Core 7 (Wave 2, `uio[7:4]`, `SHARED_2`): SPI Master Mode 3 (`CPOL=1, CPHA=1`)
- Runs concurrently with Core 1 Mode 2 on upper domain `uio[7:4]`
- Verifies idle `SCK == 1` on `CS` falling edge; shifts MOSI (`0x96`) on leading falling edge and samples slave MISO (`0x69`) on trailing rising edge
- BFM verifies captured `MOSI=0x96`; expected RX in Core 7 `TX_FIFO`: `0x69`

---

## 6. Differential Co-Simulation (Golden Model)

**Files:** `verif/golden_model.py`, `verif/tb_diff_cosim.v`
**Pass Flag:** `V2 PIPELINED SRAM DIFFERENTIAL VERIFICATION PASSED`

### Scenario 6.1 — Randomized Instruction-Level Verification
- Python golden model (`GoldenCoreV2`) implements the complete 2-stage IF/EX pipeline:
  - Flush logic, skid buffer, stall detection, branch prediction
  - All 16 opcodes (ADD, SUB, AND, XOR, SHR, SHL, NOP, LOADIB, SET0, SET1, LOADI, LOAD, STORE, JMP, JMPNZ, JMPC)
  - Internal register reads (ACC, B, R2, R3, FLAGS, PIN_DIR)
  - MMIO reads (RX_FIFO, PIN_STATE, TIMER_L)
  - TX/RX FIFO stall interactions
- **20 random seeds × 500 cycles = 10,000 cycle-accurate comparisons**
- Each seed generates a random 240-instruction program + 1024-entry pin/RX stimulus
- RTL trace (Icarus Verilog) compared field-by-field: `(PC, ACC, B, FLAGS, PIN_OUT, PIN_DIR, TX_DATA, TX_WE)`
- Any single-field mismatch is a hard failure

### Scenario 6.2 — Verilog Co-Simulation Harness
- `tb_diff_cosim.v` instantiates standalone `cpu_core` + SRAM + FIFO + timer
- Loads random program via `$readmemh`, drives pin/RX stimulus from hex files
- Writes per-cycle trace to `verif/rtl_trace.txt` for golden model comparison
- Validates stall logic, timer zero-wait, overrun flag, and FIFO depth interactions

---

## 7. Mutation Testing Campaign

**File:** `verif/run_mutations.py`
**Pass Flag:** `MUTATION CAMPAIGN SUMMARY: 10/10 mutants killed (100%)`

Injects 10 realistic RTL faults and verifies they are caught by the differential golden model and/or formal SVA assertions.

| ID  | Mutation | File | Description |
|-----|----------|------|-------------|
| M01 | FIFO overflow guard removed | `fifo.v` | `if (we && !full)` → `if (we)` |
| M02 | FIFO empty flag off-by-one | `fifo.v` | `count == 0` → `count == 1` |
| M03 | FIFO full flag off-by-one | `fifo.v` | `count == DEPTH` → `count == DEPTH - 1` |
| M04 | CPU carry flag stuck-at-zero | `cpu_core.v` | `flag_carry <= add_res[8]` → `flag_carry <= 1'b0` |
| M05 | CPU zero flag stuck-at-one | `cpu_core.v` | `flag_zero <= (add_res[7:0] == 0)` → `flag_zero <= 1'b1` |
| M06 | CPU SUB inverted to ADD | `cpu_core.v` | `acc - b_reg` → `acc + b_reg` |
| M07 | CPU SHL stuck (no shift) | `cpu_core.v` | `acc <= {acc[6:0], 1'b0}` → `acc <= acc` |
| M08 | CPU SHR stuck (no shift) | `cpu_core.v` | `acc <= {1'b0, acc[7:1]}` → `acc <= acc` |
| M09 | JMPNZ condition inverted | `cpu_core.v` | `!flag_zero` → `flag_zero` |
| M10 | Pipeline stall ignored | `cpu_core.v` | `if (mem_stall)` → `if (1'b0)` |

Each mutant is tested against:
1. 10-seed differential golden model (5,000 cycles)
2. FIFO-specific mutations also checked against formal SVA assertions

**Target: 100% mutation kill rate**

---

## 8. Formal Verification (SVA + BMC)

### 8.1 SymbiYosys Bounded Model Checking

**Files (5 targets in `formal/`):** `formal/protocol_emulator.sby` (depth `32`, `dvitantri_shodhana` + `fifo`), `formal/cpu_core.sby` (depth `24`, `cpu_core` + `decoder`), `formal/decoder.sby` (depth `4`, `decoder`), `formal/fifo.sby` (depth `20`, `fifo`), `formal/timer.sby` (depth `20`, `timer`)
**Engines:** SMT-BMC (bounded) + SMT-Prove (k-induction), `multiclock on`

**Properties proven:**
- FIFO count never exceeds DEPTH
- FIFO empty flag ↔ `count == 0`
- FIFO full flag ↔ `count == DEPTH`
- Empty and full are mutually exclusive
- Shadow count tracks DUT count (induction invariant)

### 8.2 Simulation-Based SVA Runner

**File:** `formal/tb_formal_assertions.v`
**Pass Flag:** `सर्व-औपचारिक-प्रमाणानि सिद्धानि!`

| Check | Description |
|-------|-------------|
| FIFO push to full | Push 8 bytes (`8'h10..8'h17`, `DEPTH=8`), verify `full` flag asserts |
| Overflow write guard | Write `0xEE` to full FIFO, verify it is ignored and does not overwrite stored bytes |
| FIFO drain & order | Pop 8 bytes, verify exact FIFO ordering (`8'h10..8'h17`) and `empty` flag re-asserts |
| Pin non-contention | `pin_dir_a & pin_dir_b == 0` for orthogonal directions (`4'b0101` & `4'b1010`) |

### 8.3 SVA Formal Module

**File:** `formal/formal_protocol_emulator.sv`

Instantiates:
- **Two-Wire Debug controller** (`dvitantri_shodhana`) — verifies reset deassertion of `virama_sanketa`
- **FIFO under test** with `anyseq` stimuli — formal solver explores all reachable states
- **Abstract shadow count** tracks FIFO depth; combinational `always @(*)` assertions tie it to DUT's internal count and enforce invariants safely under `multiclock on` k-induction

### 8.4 Cocotb Formal Property Tests

**File:** `formal/test_formal_cocotb.py`

| Test | Properties Checked |
|------|-------------------|
| `test_formal_fifo_invariants` | FIFO starts empty, reaches full after 8 pushes, returns to empty after 8 pops |
| `test_formal_debug_controller_invariants` | Debug halt signals reset to zero after reset deassertion |

---

## 9. Regression Suite

**File:** `regress/run_regression.py`

Three-phase automated regression:

| Phase | Checks |
|-------|--------|
| **1/3: RTL & Config Integrity** | Core RTL source files present; `config.json` routing obstructions & `GRT_MACRO_EXTENSION` macro checks |
| **2/3: Timing & Constraints** | `custom.sdc` contains `create_clock` and `set_false_path` |
| **3/3: Full-Chip Simulation** | Runs `dasha_kendra_pariksha.py` (10 suites: `tb_10core_simultaneous.v`, `tb_upper_cores_edge_cases.v`, `tb_isa_crc_timer_i2c_cases.v`, `tb_can_swd_jtag_simultaneous.v`, `tb_spi_modes_i2c_slave_simultaneous.v`, `tb_onewire_ps2_midi_simultaneous.v`, `tb_ws2812_servo_ir_simultaneous.v`, `tb_lin_hdlc_dshot_simultaneous.v`, `tb_usb_ls_crc_simultaneous.v`, and `formal/tb_formal_assertions.v`) via Icarus Verilog |

---

## 10. Assembler & Reference Models

**File:** `verif/dasha_kendra_pariksha.py`

### 10.1 — 16-bit Instruction Assembler (`द्वितीय_संस्करण_संयोजक`)
- Assembles all 16 opcodes into 16-bit unified instruction words
- Supports labels with forward references
- Register operand lookup table (`ACC`, `B`, `R2`, `R3`, `TX_FIFO`, `RX_FIFO`, `PIN_STATE`, `TIMER_L`/`TIMER_H`, `FLAGS`, `SHARED_0..3`, `CRC_DATA`, `CRC_CTRL`, `PIN_DIR`)
- Builds verified firmware for all 10 cores plus `अतिरिक्त_परीक्षा_कार्यक्रमाः()` (`--dump-hex`)

### 10.2 — CRC-16-IBM Reference Engine (`सार्वत्रिक_चक्रिय_गणक`)
- Bit-by-bit reflected CRC computation with configurable width, polynomial, and seed matching `sarvatrika_chakriya_punaravritti`
- Used in `--dump-hex` and `test/test_cocotb_protocols.py`

### 10.3 — Icarus Verilog Compilation + UTF-8 VVP Patch
- Compiles full chip (`tt_um_protocol_emulator`, all RTL modules, `RM_IHPSG13_1P_256x16_c2_bm_bist_sim.v`, testbench) and standalone formal checks
- Patches Icarus Verilog 12 VVP files for UTF-8 Sanskrit task/module symbols
- Runs simulation and checks for pass flag in stdout

---

## 11. Cocotb Protocol Verification Suite

**File:** `test/test_cocotb_protocols.py`
**Target:** 10-core v2 RTL (`tt_um_protocol_emulator`, using `0x00..0x09` SRAM load, `0x10..0x19` RX push, `0x20..0x29` TX pop, `0x60..0x6E` CRC config, Two-Wire Debug `0x4000|k<<10`)

| Test | Protocol / Subsystem Covered |
|------|------------------------------|
| `test_युआर्ट_अन्तर्केन्द्र_संवादः` | Core 0 → `SHARED_0` → Core 1 pipeline (`0x42 + 0x11 = 0x53`), SPI `0x1F` rejection, `core_gen[0].rx_f` / `core_gen[1].tx_f` & `global_irq` |
| `test_द्विदिश_लूपबैकः` | Pin domain loopback `uio[3:0]` (Core 0 out `0x5`) → `uio[7:4]` (Core 6 reads + `0xA0` = `0xA5`) |
| `test_सार्वत्रिक_चक्रिय_गणकः` | SPI-configured CRC-16/IBM (`0x8005`, seed `0`, `ref=11`) fed byte `0x31` by Core 9 → `0x947E` |
| `test_जे_टैग_संकेत_जननम्` | Core 2 JTAG Test-Logic-Reset: 5 `TCK` rising edges with `TMS=1` on `uio[2:0]` |
| `test_मैनचेस्टर_संकेत_जननम्` | Core 7 IEEE 802.3 differential Manchester encoding of `0xA5` on `uio_out[5]` (≥8 phase transitions) |

---

## Verification Coverage Summary

| Category | Method | Coverage |
|----------|--------|----------|
| **Functional (all 10 cores)** | Directed simulation | All 16 opcodes, all protocols, all MMIO registers |
| **ISA corner cases** | Directed simulation | SUB borrow, SHL/SHR carry/zero, conditional branches, FLAGS read |
| **Inter-core communication** | Directed simulation | 4-stage shared pipeline, barrier sync, same-cycle contention priority |
| **Peripheral protocols** | BFM + monitor + cocotb | SPI Master (Modes 0–3), UART TX/RX, Manchester TX, JTAG TAP Master, Open-Drain, I2C Master + Slave, CAN 2.0A TX/RX (bit-stuffing), ARM SWD Master, CRC widths 1–31 (incl. CRC-8/16) |
| **Timer** | Directed simulation | 16-bit timer (>255 cycles, `TIMER_L` before `TIMER_H`), stall/zero-wait |
| **Debug infrastructure** | Directed simulation | Halt/resume, live/halted `READ_PC`, all `READ_REG` selectors, core ID clamp |
| **Pipeline correctness** | Differential co-sim | 20 seeds × 500 cycles, branch flush, skid buffer, stalls |
| **Fault detection** | Mutation testing | 10/10 mutants killed (100%) |
| **FIFO properties** | Formal (SVA + BMC/cocotb) | Depth=8, empty, full, overflow guard, read ordering, mutual exclusion |
| **Pin safety** | Formal + directed | Non-contention invariant, `uio[3:0]`/`uio[7:4]` domain isolation |
| **Multi-protocol concurrency** | Directed simulation | CAN+SWD+JTAG (4 cores), SPI Modes 1/2/3 + I2C Slave (4 cores), 10-core full-chip |
| **Physical design** | Regression checks | Config integrity, SDC constraints, routing obstructions |
