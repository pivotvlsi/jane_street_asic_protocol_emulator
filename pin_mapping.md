# Detailed Pin Mapping and Hardware Interface (`v2-sram-10core`)

This document specifies the physical pinout and bus multiplexing for the **10-Core Pipelined SRAM Protocol Emulator ASIC** ([`tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v)) mapped to Tiny Tapeout on **IHP 130 nm CMOS5L (`ihp-sg13cmos5l`)**.

---

## 1. Physical Pin Assignment Table

| Tiny Tapeout Pin | Signal Name | Direction | Connected To | Description |
| :--- | :--- | :--- | :--- | :--- |
| **System Pins** | | | | |
| `clk` | `clk` | Input | All Internal Blocks | Main System Clock (50 MHz target / `CLOCK_PERIOD = 20 ns`) |
| `rst_n` | `rst_n` | Input | `punahsthapana_samakalana_prathama` | Active-Low Asynchronous Reset (2-stage sync + per-core reset FFs) |
| `ena` | `ena` | Input | Top-level Module | Tiny Tapeout module enable |
| **Dedicated Inputs (`ui_in[7:0]`)** | | | | |
| `ui_in[0]` | `SPI_CS` | Input | [`spi_slave.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/spi_slave.v) | Active-Low Chip Select for SRAM (`0x00..0x09`), FIFOs (`0x10..0x29`), and CRC (`0x60..0x6F`) |
| `ui_in[1]` | `SPI_SCLK` | Input | [`spi_slave.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/spi_slave.v) | Mode 0 SPI Clock from host MCU (RP2040) |
| `ui_in[2]` | `SPI_MOSI / DBG_DIN` | Input | `spi_inst` & `dbg_ctrl` | Shared serial input: sampled by `spi_inst` on `SPI_SCLK` when `SPI_CS = 0`; sampled by `dbg_ctrl` on `DBG_SCLK` |
| `ui_in[3]` | `DBG_SCLK` | Input | [`dvitantri_shodhana.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/dvitantri_shodhana.v) | Serial Clock for Two-Wire Debugger (hold `0` during active SPI transactions) |
| `ui_in[7:4]` | `Unused` | Input | Top-level tie-off | Unused (`_unused_ui_inputs`) |
| **Dedicated Outputs (`uo_out[7:0]`)** | | | | |
| `uo_out[0]` | `SPI_MISO` | Output | [`spi_slave.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/spi_slave.v) | Serial output for reading Core `0..9` `TX_FIFO` (`0x20..0x29`) |
| `uo_out[1]` | `INTERRUPT` | Output | Global Flag OR | Active-High when any core has `tx_overrun`, non-empty `RX_FIFO`, or non-empty `TX_FIFO` |
| `uo_out[6:2]` | `Unused` | Output | Top-level constant | Driven to `5'b00000` |
| `uo_out[7]` | `DBG_DOUT` | Output | [`dvitantri_shodhana.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/dvitantri_shodhana.v) | Serial data out for Two-Wire Debugger inspection |
| **Bidirectional I/O Pins (`uio[7:0]`)** | | | | |
| `uio[3:0]` | `PROTOCOL_BUS_LO[3:0]` | Bidi | Cores `0..5` | Lower 4-bit protocol bus (`core_pin_dir[0..5]`, `core_pin_out[0..5]`) |
| `uio[7:4]` | `PROTOCOL_BUS_HI[3:0]` | Bidi | Cores `6..9` | Upper 4-bit protocol bus (`core_pin_dir[6..9]`, `core_pin_out[6..9]`) |

---

## 2. Split Bidirectional Pin Sharing Architecture

The 8 bidirectional pins (`uio[7:0]`) are partitioned cleanly into **two isolated 4-bit domains** in [`tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v#L336-L354):

* **Lower Domain (`uio[3:0]`, Cores 0–5):**
  $$\text{uio\_oe}[3:0] = \bigvee_{k=0}^{5} \text{core\_pin\_dir}[k], \qquad \text{uio\_out}[3:0] = \bigvee_{k=0}^{5} (\text{core\_pin\_dir}[k] \ \& \ \text{core\_pin\_out}[k])$$
* **Upper Domain (`uio[7:4]`, Cores 6–9):**
  $$\text{uio\_oe}[7:4] = \bigvee_{k=6}^{9} \text{core\_pin\_dir}[k], \qquad \text{uio\_out}[7:4] = \bigvee_{k=6}^{9} (\text{core\_pin\_dir}[k] \ \& \ \text{core\_pin\_out}[k])$$
* **Input Broadcast:** Cores `0..5` read `uio_in[3:0]` and Cores `6..9` read `uio_in[7:4]` via `LOAD PIN_STATE` (`0x6`), allowing both pin clusters to run independent protocols simultaneously without interfering.

### Shared `ui_in[2]` (`SPI_MOSI` / `DBG_DIN`) Ownership & Mutual Exclusion
Both `spi_inst` and `dbg_ctrl` sample `ui_in[2]` and rely on **host-enforced clock/CS separation**:
* **SPI Phase:** Assert `ui_in[0] = 0` (`SPI_CS`) and clock `ui_in[1]` (`SPI_SCLK`) while keeping `ui_in[3] = 0` (`DBG_SCLK` idle).
* **Debug Phase:** Hold `ui_in[0] = 1` (`SPI_CS` inactive) and clock `ui_in[3]` (`DBG_SCLK`). In [`spi_slave.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/spi_slave.v#L114-L123), `spi_cs == 1` resets `bit_cnt` and phase state.

---

## 3. Protocol Pin Mapping Reference (Per 4-Bit Cluster Bus)

| Protocol | `pin[0]` (`uio[0]`/`[4]`) | `pin[1]` (`uio[1]`/`[5]`) | `pin[2]` (`uio[2]`/`[6]`) | `pin[3]` (`uio[3]`/`[7]`) | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **UART** | `TX` | `RX` | - | - | Full-duplex across two cores (tested on Cores 0–5 & 6–9) |
| **SPI Master (Modes 0–3)** | `CS_N` | `SCLK` | `MOSI` | `MISO` | Full-duplex 4-wire master (`SET0`/`SET1` + `PIN_STATE`) |
| **Manchester TX** | `MAN_TX` | `MAN_N` | - | - | Differential or single-ended Manchester output |
| **JTAG (IEEE 1149.1)** | `TCK` | `TMS` | `TDI` | `TDO` | 4-wire TAP Master (`protocols/jtag/jtag_master.asm`) |
| **SWD (ARM Debug)** | `SWCLK` | `SWDIO` | - | - | Half-duplex bidirectional `SWDIO` via `PIN_DIR` turnaround |
| **CAN 2.0A/B** | `CAN_TX` | `CAN_RX` | - | - | External CAN transceiver interface |
| **I2C** | `SDA` | `SCL` | - | - | Open-drain via `PIN_DIR` toggling with `pin_out = 0` |
| **USB 1.1 Low-Speed** | `D+` | `D-` | - | - | External 1.5 kOhm pull-up on `D-` |
| **10BASE-T Ethernet** | `TX+` | `TX-` | `RX` | - | Requires external line driver + RX comparator/PHY |
