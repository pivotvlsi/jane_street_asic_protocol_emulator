# Architecture and Understanding of `spi_slave.v`

[`spi_slave.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/spi_slave.v) bridges the external host MCU (such as an RP2040) and all **10 internal cores**, their **256 x 16 SRAMs**, their **20 hardware FIFOs**, and the **Universal CRC-32 engine** over a 4-wire **SPI Mode 0** interface (`CPOL = 0, CPHA = 0`).

---

## 1. Synchronization & Registered Command Pipeline

* **Clock Domain Crossing:** `spi_sclk` (`ui_in[1]`) passes through a 2-stage flip-flop synchronizer (`sclk_sync1`, `sclk_sync2`) clocked by the 50 MHz system clock `clk` to generate single-cycle `sclk_rise` and `sclk_fall` pulses.
* **Transaction Framing (`spi_cs` on `ui_in[0]`):** While `spi_cs == 1`, all byte/instruction phase flags, bit counter (`bit_cnt`), and one-hot decode registers reset cleanly. When `spi_cs` drops LOW, the first 8-bit byte received on `spi_mosi` (`ui_in[2]`) is decoded on bit 7 (`bit_cnt == 3'd7`).
* **Registered Command Decode (Timing Closure):** Rather than routing a high-fanout combinational mux from `cmd_byte`, bit 7 of the command byte registers one-hot control signals (`dec_sram_wr`, `dec_rx_wr`, `dec_tx_rd`, `dec_crc_wr`, `dec_core_onehot[9:0]`), keeping the 50 MHz SPI path shallow.

---

## 2. Supported SPI Commands

| Command Byte | Target | Direction | Payload & Hardware Action |
| :--- | :--- | :--- | :--- |
| **`0x00 .. 0x09`** | Core `0..9` Instruction SRAM | Host -> ASIC | Continuous stream of **16-bit instructions (MSB first, then LSB)**. Every second payload byte increments `sram_waddr` (starting from `0x00`) and pulses `sram_we[core]`. |
| **`0x10 .. 0x19`** | Core `0..9` `RX_FIFO` | Host -> ASIC | Each payload byte pushes 8-bit data into the selected core's RX FIFO via `rx_fifo_we[core]`. |
| **`0x20 .. 0x29`** | Core `0..9` `TX_FIFO` | ASIC -> Host | Selects the target core's TX FIFO via one-hot `tx_selected_byte` mask, drives `spi_miso` (`uo_out[0]`), and pulses `tx_fifo_re[core]` once per popped byte on the first payload bit (`tx_bit0_ready`). |
| **`0x60 .. 0x6F`** | Universal CRC-32 Engine | Host -> ASIC | Writes `cmd_byte[3:0]` (`0x0..0xE`) in [`sarvatrika_chakriya_punaravritti.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/sarvatrika_chakriya_punaravritti.v) (`0x0` width, `0x1..0x4` polynomial, `0x5..0x8` seed, `0x9..0xC` XOR-out, `0xD` reflection flags, `0xE` re-seed trigger). |

Invalid core IDs (`cmd_byte[3:0] > 4'd9`) yield `cur_core_ok == 0` (`cur_onehot == 10'd0`), safely ignoring out-of-range commands.
