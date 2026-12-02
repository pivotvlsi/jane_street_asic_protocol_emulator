# 10-Core Protocol Emulator ASIC: Master Feature Specification & Capability Matrix

Designed and developed by **[PivotVLSI](https://pivotvlsi.in/)** for the **Jane Street ASIC Hardware Challenge / Protocol Emulator Competition**, targeting **IHP 130 nm CMOS5L (`ihp-sg13cmos5l`)** at **50 MHz** (`20 ns` clock period).

---

## 1. Executive Summary & Core Architectural Highlights

The **10-Core Pipelined SRAM Protocol Emulator** ([`src/tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v)) replaces fixed-function UART/SPI/I2C macros with **10 independent 2-stage (`IF -> EX`) 8-bit accumulator cores (`Core 0`–`Core 9`)** backed by **10 hard `256 x 16` SRAM macros (`RM_IHPSG13_1P_256x16_c2_bm_bist`)**, hardware-stalled shared pipeline registers, hot-swappable SPI firmware loading, a universal 32-bit CRC engine, and a 10-core two-wire debugger.

### Key Hardware Specifications
- **Processing Cores:** **10 independent cores (`Core 0..9`)** executing 16-bit instructions (`1 cycle/inst`, `2 cycles` on taken branches).
- **Instruction Memory:** **10 x `256 x 16` synchronous IHP SRAMs** (`256` instructions = `512 Bytes` per core, `5,120 Bytes` total), dynamically flashed over SPI (`0x00..0x09`).
- **Dual 4-Bit Protocol Buses:**
  - `uio[3:0]` shared across **Cores 0–5**
  - `uio[7:4]` shared across **Cores 6–9** (enables simultaneous independent protocol clusters)
- **Inter-Core Synchronization:** `SHARED_0..SHARED_3` (`0x9..0xC`) with hardware read-stall & valid-clear synchronization (`Core 9 > ... > Core 0` write priority).
- **Hardware Acceleration & Peripherals (Per Core):**
  - **16-bit Hardware Timers** (`TIMER_L` at `0x7`, `TIMER_H` at `0x8`) with hardware stalling on `LOAD TIMER_L`.
  - **20x 8-Byte FIFOs** (one `RX_FIFO` and one `TX_FIFO` per core) with `STATUS_FLAGS[6]` TX overrun detection and global host interrupt `uo_out[1]`.
  - **Universal CRC-32 Accelerator (`sarvatrika_chakriya_punaravritti`):** Configurable width (`1..32`), polynomial, initial seed, XOR-out mask, and `RefIn`/`RefOut` flags via SPI `0x60..0x6E`; accessed by all cores via `CRC_DATA` (`0xD`) and `CRC_CTRL` (`0xE`).
- **Two-Wire Real-Time Debugger (`dvitantri_shodhana`):** 16-bit serial control frame (`[15:14]=cmd`, `[13:10]=core_id 0..9`, `[9:6]=reg_addr`, `[0]=halt/resume`) over `ui_in[3]`, `ui_in[2]`, `uo_out[7]`.

---

## 2. Protocol & Verification Matrix

| Component / Suite | Topology / Scope | Verification Target | Status |
| :--- | :--- | :--- | :--- |
| **Simultaneous 10-Core Multi-Protocol** | Cores 0–5 (`uio[3:0]`) + Cores 6–9 (`uio[7:4]`): SPI Master, UART TX/RX, Manchester TX, Async RX, Hardware Timer, CRC-32, Shared Regs, Two-Wire Debug | [`verif/tb_10core_simultaneous.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/tb_10core_simultaneous.v) | **PASS** |
| **Upper-Core (6–9) Edge Cases** | FIFO isolation, invalid SPI core ID (`>9`) rejection, `uio[3:0]` vs `uio[7:4]` isolation, `Core 9 > ... > Core 0` priority, TX FIFO overrun flag (`FLAGS[6]`), dynamic CRC-16-CCITT preload | [`verif/tb_upper_cores_edge_cases.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/tb_upper_cores_edge_cases.v) | **PASS** |
| **Differential Golden Model** | `10,000` randomized cycles (`20` seeds × `500` cycles) comparing `cpu_core` + `fifo` + `timer` vs Python `GoldenCoreV2` | [`verif/golden_model.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/golden_model.py) | **PASS** (`0` mismatches) |
| **RTL Mutation Campaign** | 10 injected faults (FIFO guards/flags, ALU carry/zero/sub/shifts, `JMPNZ`, `mem_stall`) | [`verif/run_mutations.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/run_mutations.py) | **PASS** (`10/10` killed) |
| **Formal Invariants (SVA / SymbiYosys)** | `fifo` depth/empty/full & no-overflow/underflow invariants + `dvitantri_shodhana` pin contention / debug isolation | [`formal/protocol_emulator.sby`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/protocol_emulator.sby)<br>[`formal/formal_protocol_emulator.sv`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/formal/formal_protocol_emulator.sv) | **Configured** |
| **Protocol Firmware Library (`protocols/`)** | 34 `.asm` routines covering UART, SPI Modes 0–3, I2C (7/10-bit, arb), Ethernet 10BASE-T, USB 1.1 LS, Manchester, CAN, SWD, JTAG | `protocols/*/*.asm` | **34/34 Assemble (v2 16-bit)** |

---

## 3. Hardware Subsystems Summary

### 3.1 Universal CRC Accelerator (`sarvatrika_chakriya_punaravritti`)
* **SPI Host Config (`0x60..0x6E`):** `0x60` width, `0x61..0x64` polynomial, `0x65..0x68` seed, `0x69..0x6C` XOR-out, `0x6D` `[RefOut, RefIn]`, `0x6E` re-seed trigger.
* **Core MMIO:** `STORE CRC_DATA` (`0xD`) feeds 1 byte; `STORE CRC_CTRL` (`0xE`) selects byte slice `ACC[1:0]` (`0..3`) and optionally re-seeds (`ACC[2]=1`); `LOAD CRC_DATA` (`0xD`) returns the selected output byte immediately.

### 3.2 Two-Wire Real-Time Debugger (`dvitantri_shodhana`)
* **Commands (`[15:14]`):** `00` NOP (`0xAAAA` response), `01` Halt/Resume (`[13:10]=core_id`, `[0]=1 halt / 0 resume`), `10` Read Register (`[9:6]=reg_addr`: `0x0=ACC`, `0x1=B`, `0x2=R2`, `0x3=R3`, `0x8=FLAGS`, `0xE=PIN_DIR`, `0xF=PIN_OUT`), `11` Read `pc_ex`.
