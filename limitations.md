# Protocol Emulator Architecture: Known Limitations, Constraints & Resolutions

Designed for **IHP 130 nm CMOS5L (`ihp-sg13cmos5l`)** on Tiny Tapeout (`8x4` tiles, `50 MHz`), the **10-Core Pipelined SRAM Protocol Emulator** makes deliberate hardware/software trade-offs to fit 10 cores, 10 SRAM macros, 20 FIFOs, a 32-bit CRC engine, and a two-wire debugger in a single 32-tile die.

---

## 1. Global Hardware & Architecture Constraints

### 1.1 Software Bit-Shifting Overhead vs. Multi-Core Pipelining
`cpu_core.v` is a compact 8-bit accumulator core with 1-bit shifts (`SHL`, `SHR`) and no hardware multiplier or barrel shifter.
* **Constraint:** Single-core bit deserialization/shifting limits monolithic line rates.
* **Resolution:** Multi-core pipelining across `SHARED_0..3` (`0x9..0xC`) lets dedicated front-end cores sample pins while downstream cores assemble bytes, now with **10 cores** (`0..5` on `uio[3:0]`, `6..9` on `uio[7:4]`).

### 1.2 No Hardware Interrupts
* **Constraint:** Cores have no IRQ lines or call stack; blocking I/O relies on `mem_stall`.
* **Resolution:** Full-duplex and multi-lane protocols assign separate TX and RX cores (or run simultaneously on the two isolated pin domains `uio[3:0]` and `uio[7:4]`).

### 1.3 Instruction Memory Depth (Resolved via 10 x `256 x 16` Hard SRAMs)
* **Legacy Constraint:** Earlier DFF-based prototypes were capped at 128 nibbles per core.
* **v2 Resolution:** Each of the 10 cores has a dedicated **`256 x 16` IHP SRAM macro** (`256` 16-bit instructions per core), dynamically programmed over SPI (`0x00..0x09`).

### 1.4 Overrun Error Detection (`FLAGS[6]`)
When a core executes `STORE TX_FIFO` (`0x4`) while the 8-byte TX FIFO is full, `mem_stall` holds the pipeline until the host drains a byte via SPI (`0x20..0x29`), and **`tx_overrun_k` latches HIGH** into `FLAGS` bit 6 (`{1'b0, overrun_flag, 4'b0000, flag_carry, flag_zero}`). Reading `FLAGS` (`LOAD 0x8`) clears `tx_overrun_k`.

### 1.5 Address Space Collision on `0xD` / `0xE` (`CRC` vs. `SHARED_4/5`)
* **Constraint:** Only **4** non-colliding shared pipeline registers exist for inter-core handshaking: **`SHARED_0..SHARED_3` (`0x9..0xC`)**.
* **CRC Sharing:** Addresses `0xD` (`CRC_DATA`) and `0xE` (`CRC_CTRL`) share slots with the CRC-32 accelerator (`LOAD 0xD` returns `crc_result_byte` immediately without stalling; `STORE 0xE` selects CRC slice `0..3` and re-seeds while also writing `shared_reg[5]`). Multi-core pipelines must use `0x9..0xC` for general inter-core queues.

### 1.6 Direct Addressing Only & Shared `ui_in[2]`
* **No indirect pointers:** Firmware must use direct `LOAD`/`STORE` register addresses (`0x0..0xF`).
* **Shared `ui_in[2]` (`SPI_MOSI` / `DBG_DIN`):** Host must hold `DBG_SCLK` (`ui_in[3]`) low during SPI transactions (`SPI_CS = 0`), and keep `SPI_CS = 1` when clocking `DBG_SCLK`.

### 1.7 Shared Pin Clusters (`uio[3:0]` vs. `uio[7:4]`)
* Cores `0..5` logically OR onto `uio[3:0]` (masked by `core_pin_dir[0..5]`), and Cores `6..9` logically OR onto `uio[7:4]`. **GPIO ownership is not arbitrated in hardware** — firmware must manage pin ownership explicitly so that only one core asserts `pin_dir = 1` on a given pin at any time.

---

## 2. Protocol & Silicon Integration Constraints

* **High-Speed Protocol Timing:**
  * **UART:** Cycle-exact sampling verified in simulation (`tb_10core_simultaneous.v`).
  * **10BASE-T Ethernet:** Requires external analog differential line driver (`TX+/TX-`) and external comparator/PHY feeding digital `RX`; at 50 MHz (`20 ns`), 50 ns half-bits alternate 2 and 3 cycles ($\pm 10\text{ ns}$ jitter).
  * **USB 1.1 Low-Speed (`1.5 Mbps`):** 33 cycles/bit at 50 MHz (~1% error); requires external `1.5 kOhm` pull-up on `D-`. USB Full-Speed (`12 Mbps`) is outside bit-banging limits.
  * **CAN 2.0:** `can_cpu1_rx_unstuffer.asm` currently handles CAN RX sampling/deserialization without RX bit unstuffing.
* **Protocol Assembly Migration:** All `34` `.asm` files in `protocols/` now assemble cleanly under `द्वितीय_संस्करण_संयोजक` in `verif/dasha_kendra_pariksha.py`; standalone protocol-level simulation testbenches beyond the 10-core suite in `verif/` remain to be added per-protocol if needed.
* **Physical Design Macro Floorplan:** IHP `RM_IHPSG13_1P_256x16_c2_bm_bist` has `Metal2` signal pins only along one edge (`y_local = [0, 0.26]`), solid `Metal3` `OBS`, and partial `Metal4` `OBS` (`46.6%`) leaving `VDD!/VDDARRAY!/VSS!` columns exposed. [`src/config.json`](src/config.json) adds pin-safe `ROUTING_OBSTRUCTIONS`, `GRT_MACRO_EXTENSION: 1`, and `FP_MACRO_VERTICAL_HALO: 14` with `sram_5..9` at `y = 574.56`, and single-layer vertical Metal4 PDN stripes avoid SRAM channel shorts; OpenLane/LibreLane GDS, DRC, LVS, and precheck CI has already passed cleanly ([`GDS_SPEC.md`](GDS_SPEC.md), run `47972773408` @ `857cc9b`: `0` DRT violations, `0` LVS errors, `30,111` nets matched).
