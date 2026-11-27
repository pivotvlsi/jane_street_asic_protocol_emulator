# Detailed Pin Mapping and Hardware Interface

This document specifies the exact physical pinout and signal routing for the **6-Core Protocol Emulator ASIC** mapped to the 24 standard user I/O pins of the Tiny Tapeout framework on IHP 130nm CMOS5L (`ihp-sg13cmos5l`).

---

## 1. Physical Pin Assignment Table

| Tiny Tapeout Pin | Signal Name | Direction | Connected To | Description |
| :--- | :--- | :--- | :--- | :--- |
| **System Pins** | | | | |
| `clk` | `clk` | Input | All Internal Blocks | Main System Clock (50 MHz signoff) |
| `rst_n` | `rst_n` | Input | All Internal Blocks | Active-Low Asynchronous Global Reset |
| `ena` | `ena` | Input | Top-level Module | Module Enable (Tiny Tapeout power gating signal) |
| **Dedicated Inputs (`ui_in[7:0]`)** | | | | |
| `ui_in[0]` | `SPI_CS` | Input | Hardware SPI Slave | Active-Low Chip Select for instruction RAM & FIFO loading |
| `ui_in[1]` | `SPI_SCLK` | Input | Hardware SPI Slave | High-Speed SPI Clock from host MCU (RP2040) |
| `ui_in[2]` | `SPI_MOSI / DBG_DIN` | Input | SPI Slave & Debug Controller | Shared serial data input: sampled by `spi_inst` on `SPI_SCLK` (`ui_in[1]`) when `SPI_CS=0`; sampled by `dbg_ctrl` on `DBG_SCLK` (`ui_in[3]`) |
| `ui_in[3]` | `DBG_SCLK` | Input | Two-Wire Debug Controller | Dedicated Serial Clock for Two-Wire Debugger (`dvitantri_shodhana`). Must remain idle (`0`) during SPI transfers (`SPI_CS=0`) |
| `ui_in[4]` | `Unused` | Input | Top-level Module | Unused in tapeout silicon (`tt_um_protocol_emulator.v`); used as `cpu0_run` in legacy simulation wrapper `rtl/top.v` |
| `ui_in[5]` | `Unused` | Input | Top-level Module | Unused in tapeout silicon (`tt_um_protocol_emulator.v`); used as `cpu1_run` in legacy simulation wrapper `rtl/top.v` |
| `ui_in[6]` | `Unused` | Input | Top-level Module | Unused in tapeout silicon (`tt_um_protocol_emulator.v`); used as `cpu2_run` in legacy simulation wrapper `rtl/top.v` |
| `ui_in[7]` | `Unused` | Input | Top-level Module | Unused in tapeout silicon (`tt_um_protocol_emulator.v`); used as `cpu3_run` in legacy simulation wrapper `rtl/top.v` |
| **Dedicated Outputs (`uo_out[7:0]`)** | | | | |
| `uo_out[0]` | `SPI_MISO` | Output | Hardware SPI Slave | Master-In-Slave-Out line for reading back CPU RX FIFOs |
| `uo_out[1]` | `INTERRUPT` | Output | Global Flag OR | Global Interrupt Notification (Active-High when any core asserts flag/data) |
| `uo_out[2]` | `Unused` | Output | Top-level Module | Unused (tied to 1'b0) |
| `uo_out[3]` | `Unused` | Output | Top-level Module | Unused (tied to 1'b0) |
| `uo_out[4]` | `Unused` | Output | Top-level Module | Unused (tied to 1'b0) |
| `uo_out[5]` | `Unused` | Output | Top-level Module | Unused (tied to 1'b0) |
| `uo_out[6]` | `Unused` | Output | Top-level Module | Unused (tied to 1'b0) |
| `uo_out[7]` | `DBG_DOUT` | Output | Two-Wire Debug Controller | Serial Data Out for Two-Wire Debugger inspection (`dvitantri_shodhana`) |
| **Bidirectional I/O Pins (`uio[7:0]`)** | | | | |
| `uio[3:0]` | `PROTOCOL_BUS[3:0]`| Bidi | CPU Cores 0-5 | Primary Protocol Bus: `uio[0]` (D+/TX/SDA/CAN_TX), `uio[1]` (D-/RX/SCL/CAN_RX), `uio[2]` (ETH RX), `uio[3]` (SPI MISO/TDO) |
| `uio[7:4]` | `PROTOCOL_BUS[7:4]`| Bidi | CPU Cores 6-9 | Secondary 4-Bit Protocol Bus (`IO4..IO7`) for concurrent multi-protocol execution on Cores 6-9 |

---

## 2. Bidirectional Pin Sharing Architecture

All 8 bidirectional pins (`uio[7:0]`) are connected to all 6 cores:
* **Output Direction (`uio_oe[7:0]`):** Calculated as a logical OR across all six core direction registers:
  $$\text{uio\_oe}[7:0] = \bigvee_{k=0}^{5} \text{cpu}k\text{\_pin\_dir}$$
* **Output Data (`uio_out[7:0]`):** Each core's output data is masked by its direction before logical OR:
  $$\text{safe\_out}_k = \text{cpu}k\text{\_pin\_dir} \ \& \ \text{cpu}k\text{\_pin\_out}$$
  $$\text{uio\_out}[7:0] = \bigvee_{k=0}^{5} \text{safe\_out}_k$$
* **Input Data (`uio_in[7:0]`):** Broadcast simultaneously to all six cores. Any core can read the live line state at any cycle via `LOAD PIN_STATE`. All 6 cores are controlled and halted/resumed via the Two-Wire Debugger (`dvitantri_shodhana`).

### Shared `ui_in[2]` (`SPI_MOSI` / `DBG_DIN`) Ownership & Mutual Exclusion
There is no top-level multiplexer on `ui_in[2]`; both `spi_inst` and `dbg_ctrl` connect to `ui_in[2]` directly and rely on **host-enforced clock/chip-select separation**:
* **SPI Phase:** Host asserts `ui_in[0] = 0` (`SPI_CS`) and clocks `ui_in[1]` (`SPI_SCLK`) while holding `ui_in[3] = 0` (`DBG_SCLK` idle). Because `dvitantri_shodhana` only shifts on `DBG_SCLK` edges, it ignores `ui_in[2]` while `DBG_SCLK` is static.
* **Debug Phase:** Host holds `ui_in[0] = 1` (`SPI_CS` inactive) and clocks `ui_in[3]` (`DBG_SCLK`). In [spi_slave.v](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/spi_slave.v#L213-L216), `spi_cs == 1` resets `bit_cnt` and locks out SPI state updates.
* **Hardware Caveat:** `dbg_ctrl` is not gated by `spi_cs` in [tt_um_protocol_emulator.v](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v#L21-L22), so the host must never toggle `DBG_SCLK` (`ui_in[3]`) during an active SPI transaction (`SPI_CS = 0`).

---

## 3. Protocol Pin Mapping Reference (Mode-Multiplexed)

> **Protocol-Mode Pin Multiplexing:** `uio[3:0]` are dynamically shared across protocols depending on which firmware image is loaded into instruction RAM over SPI. Only one protocol (or non-overlapping pin subset) may actively drive a given `uio[k]` pin at a time.

| Protocol | `uio[0]` | `uio[1]` | `uio[2]` | `uio[3]` | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **UART** | `TX` | `RX` | - | - | Core 0/1 on RX, Core 2 on TX, Core 3 Parity |
| **SPI Master (Modes 0–3)** | `CS_N` | `SCLK` | `MOSI` | `MISO` | Full-Duplex Modes 0, 1, 2, 3 (`CPOL/CPHA` selectable via firmware) |
| **JTAG (IEEE 1149.1)** | `TCK` | `TMS` | `TDI` | `TDO` | 4-wire TAP Master (`jtag_master.asm`) |
| **SWD (ARM Debug)** | `SWCLK` | `SWDIO` | - | - | Half-duplex bidirectional `SWDIO` via `PIN_DIR` turnaround |
| **CAN 2.0A/B** | `CAN_TX` | `CAN_RX` | - | - | Digital interface to external CAN transceiver (`CANH`/`CANL`), 5-bit stuffing + CRC-15 |
| **I2C** | `SDA` | `SCL` | - | - | Open-Drain via `pin_dir` toggling with `pin_out=0` |
| **USB 1.1** | `D+` | `D-` | - | - | Low-Speed J/K states, SE0 and EOP (external 1.5kΩ pull-up on D-) |
| **10BASE-T** | `TX+` | `TX-` | `RX` | - | Differential zero-skew TX (`uio[1:0]`); single-ended digital RX input (`uio[2]`) from external comparator/PHY |
