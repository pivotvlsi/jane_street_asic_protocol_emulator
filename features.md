# 10-Core Protocol Emulator ASIC: Master Feature Specification & Capability Matrix

Designed and developed by **[PivotVLSI](https://pivotvlsi.in/)** for the **Jane Street ASIC Hardware Challenge / Protocol Emulator Competition**, targeting **IHP 130 nm CMOS5L (`ihp-sg13cmos5l`)** at **50 MHz** (`20 ns` clock period).

---

## 1. Executive Summary & Core Architectural Highlights

The **10-Core Pipelined SRAM Protocol Emulator** ([`src/tt_um_protocol_emulator.v`](src/tt_um_protocol_emulator.v)) replaces fixed-function UART/SPI/I2C macros with **10 independent 2-stage (`IF -> EX`) 8-bit accumulator cores (`Core 0`–`Core 9`)** backed by **10 hard `256 x 16` SRAM macros (`RM_IHPSG13_1P_256x16_c2_bm_bist`)**, hardware-stalled shared pipeline registers, hot-swappable SPI firmware loading, a universal 32-bit CRC engine, and a 10-core two-wire debugger.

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
  - **Universal CRC-32 Accelerator (`sarvatrika_chakriya_punaravritti`):** Configurable width (`1..31`, 5-bit `vistara_panjika`), polynomial, initial seed, XOR-out mask, and `RefIn`/`RefOut` flags via SPI `0x60..0x6E`, with a 4-cycle pipeline latency (`sarvatrika_chakriya_punaravritti.v`); accessed by all cores via `CRC_DATA` (`0xD`) and `CRC_CTRL` (`0xE`).
- **Two-Wire Real-Time Debugger (`dvitantri_shodhana`):** 16-bit serial control frame (`[15:14]=cmd`, `[13:10]=core_id 0..9`, `[9:6]=reg_addr`, `[0]=halt/resume`) over `ui_in[3]`, `ui_in[2]`, `uo_out[7]`.

---

## 2. Protocol & Verification Matrix

| Component / Suite | Topology / Scope | Verification Target | Status |
| :--- | :--- | :--- | :--- |
| **Simultaneous 10-Core Multi-Protocol** | Cores 0–5 (`uio[3:0]`) + Cores 6–9 (`uio[7:4]`): SPI Master (Core 0), 4-stage MIMD pipeline (Cores 1–4), Timer+ALU (Core 5), UART TX (Core 6), Manchester TX (Core 7), Async RX (Core 8), Open-Drain + CRC-16-IBM (Core 9), Two-Wire Debug | [`verif/tb_10core_simultaneous.v`](verif/tb_10core_simultaneous.v) | **PASS** |
| **Upper-Core (6–9) Edge Cases** | FIFO isolation, invalid SPI core ID (`>9`) rejection, `uio[3:0]` vs `uio[7:4]` isolation, `Core 9 > ... > Core 0` priority, TX FIFO overrun flag (`FLAGS[6]`), dynamic CRC-16-CCITT preload | [`verif/tb_upper_cores_edge_cases.v`](verif/tb_upper_cores_edge_cases.v) | **PASS** |
| **ISA / CRC / Timer / I2C Extended Cases** | Full ALU/flags, 16-bit timer (`>255` cycles), I2C Master + ACK, full debug reg/PC readback, barrier-synced same-cycle priority, CRC-8 & CRC-16 with XOR-out/reflection | [`verif/tb_isa_crc_timer_i2c_cases.v`](verif/tb_isa_crc_timer_i2c_cases.v) | **PASS** |
| **CAN + SWD + JTAG Simultaneous** | CAN 2.0A TX/RX with 5-bit stuffing (Cores 0–1), ARM SWD Master + Target BFM (Core 2), JTAG TAP Master + Target FSM (Core 9) | [`verif/tb_can_swd_jtag_simultaneous.v`](verif/tb_can_swd_jtag_simultaneous.v) | **PASS** |
| **SPI Modes 1/2/3 + I2C Slave** | SPI Master Modes 1/2/3 (Cores 0, 1, 7) + I2C Slave Receiver with hardware ACK (Core 6) across both pin domains | [`verif/tb_spi_modes_i2c_slave_simultaneous.v`](verif/tb_spi_modes_i2c_slave_simultaneous.v) | **PASS** |
| **1-Wire + PS/2 + MIDI Simultaneous** | Dallas 1-Wire Master (Core 0), PS/2 Device TX (Core 6), MIDI TX 31.25 kbaud (Core 7) | [`verif/tb_onewire_ps2_midi_simultaneous.v`](verif/tb_onewire_ps2_midi_simultaneous.v) | **PASS** |
| **WS2812 + Servo PWM + NEC IR** | WS2812 NeoPixel TX (Core 0), Servo PWM 1.5 ms / 20 ms (Core 1), NEC IR TX (Core 2) | [`verif/tb_ws2812_servo_ir_simultaneous.v`](verif/tb_ws2812_servo_ir_simultaneous.v) | **PASS** |
| **LIN + HDLC + DShot300 Simultaneous** | LIN Bus Commander TX (Core 0), HDLC Frame TX (Core 6), DShot300 ESC TX (Core 7) | [`verif/tb_lin_hdlc_dshot_simultaneous.v`](verif/tb_lin_hdlc_dshot_simultaneous.v) | **PASS** |
| **USB Low-Speed NRZI + CRC-16** | USB 1.1 LS NRZI TX (Core 3), USB LS D+ loopback RX (Core 4), concurrent CRC-16 (Core 5) | [`verif/tb_usb_ls_crc_simultaneous.v`](verif/tb_usb_ls_crc_simultaneous.v) | **PASS** |
| **Differential Golden Model** | `10,000` randomized cycles (`20` seeds × `500` cycles) comparing `cpu_core` + `fifo` + `timer` vs Python `GoldenCoreV2` | [`verif/golden_model.py`](verif/golden_model.py)<br>[`verif/tb_diff_cosim.v`](verif/tb_diff_cosim.v) | **PASS** (`0` mismatches) |
| **RTL Mutation Campaign** | 10 injected faults (FIFO guards/flags, ALU carry/zero/sub/shifts, `JMPNZ`, `mem_stall`) | [`verif/run_mutations.py`](verif/run_mutations.py) | **PASS** (`10/10` killed) |
| **Cocotb Protocol Suite** | 5 Cocotb tests against `tt_um_protocol_emulator`: UART/shared-reg pipeline, `uio[3:0]`/`uio[7:4]` loopback, CRC-16/IBM, JTAG reset, Manchester TX | [`test/test_cocotb_protocols.py`](test/test_cocotb_protocols.py) | **5 Tests** |
| **Formal Invariants (SVA / SymbiYosys)** | 5 `.sby` targets (`bmc` + `prove`): full-chip `fifo` + `dvitantri_shodhana` (`protocol_emulator.sby`) plus module-level `cpu_core`, `decoder`, `fifo`, and `timer` proofs | [`formal/protocol_emulator.sby`](formal/protocol_emulator.sby)<br>[`formal/cpu_core.sby`](formal/cpu_core.sby)<br>[`formal/decoder.sby`](formal/decoder.sby)<br>[`formal/fifo.sby`](formal/fifo.sby)<br>[`formal/timer.sby`](formal/timer.sby) | **Configured** |
| **Protocol Firmware Library (`protocols/`)** | 34 `.asm` routines covering UART, SPI Modes 0–3, I2C (7/10-bit, arb), Ethernet 10BASE-T, USB 1.1 LS, Manchester, CAN, SWD, JTAG | `protocols/*/*.asm` | **34/34 Assemble (v2 16-bit)** |

---

## 3. Hardware Subsystems Summary

### 3.1 Universal CRC Accelerator (`sarvatrika_chakriya_punaravritti`)
* **SPI Host Config (`0x60..0x6E`):** `0x60` width (`vistara_panjika` is `reg [4:0]`, supporting `1..31` bits), `0x61..0x64` polynomial, `0x65..0x68` seed, `0x69..0x6C` XOR-out, `0x6D` `[RefOut, RefIn]`, `0x6E` re-seed trigger.
* **Core MMIO & 4-Cycle Pipeline:** `STORE CRC_DATA` (`0xD`) feeds 1 byte through 4 registered stages (`pravishti_panjika` input register -> `madhyama_sthiti_panjika` bits 0..3 -> `chakriya_sthiti_panjika` bits 4..7 -> `nirgama_shesha_datta` registered output, **4-cycle latency**); `STORE CRC_CTRL` (`0xE`) selects byte slice `ACC[1:0]` (`0..3`) and optionally re-seeds (`ACC[2]=1`); `LOAD CRC_DATA` (`0xD`) reads `nirgama_shesha_datta` non-stalling.

### 3.2 Two-Wire Real-Time Debugger (`dvitantri_shodhana`)
* **Commands (`[15:14]`):** `00` NOP (`0xAAAA` response), `01` Halt/Resume (`[13:10]=core_id`, `[0]=1 halt / 0 resume`), `10` Read Register (`[9:6]=reg_addr`: `0x0=ACC`, `0x1=B`, `0x2=R2`, `0x3=R3`, `0x8=FLAGS`, `0xE=PIN_DIR`, `0xF=PIN_OUT`), `11` Read `pc_ex`.
