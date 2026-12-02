# Protocol Emulator Architecture (`v2-sram-10core`)

This diagram illustrates the **10-Core Pipelined SRAM Protocol Emulator** ([`src/tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v)) mapped to the Tiny Tapeout `8x4` tile interface on **IHP 130 nm CMOS5L (`ihp-sg13cmos5l`)**.

The ASIC instantiates **10 independent 2-stage (`IF -> EX`) accumulator cores (`Core 0..9`)**, each paired with a hard **`256 x 16` IHP SRAM macro (`RM_IHPSG13_1P_256x16_c2_bm_bist`)**, dedicated 8-byte RX and TX FIFOs, and a 16-bit countdown timer. An SPI Mode 0 loader configures SRAMs, FIFOs, and CRC parameters, while [`dvitantri_shodhana.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/dvitantri_shodhana.v) provides per-core halt/resume and live register readout.

```text
                               +-----------------------------+
                               |     EXTERNAL RP2040 HOST    |
                               +--+-----------------------+--+
                                  | SPI Bus               | Debug Bus (ui_in[3,2])
                                  | (CS, SCLK, MOSI)      | DBG_DOUT (uo_out[7])
                                  | MISO (uo_out[0])      | INTERRUPT (uo_out[1])
==================================|=======================|=================
                                  v                       v
                         +--------+--------+      +-------+-------+
                         |  HARDWARE SPI   |      |  द्वितन्त्री शोधन  |
                         | SLAVE & ROUTER  |      | DEBUG CNTRLR  |
                         +---+----------+--+      +---+-------+---+
                             |          |             |       |
         +-------------------+----------+-------------+-------+-------------+
         | (0x00..0x09 SRAM, 0x10..0x19 RX, 0x20..0x29 TX, 0x60..0x6F CRC)   |
         v                                                                  v
  +---------------+     +---------------+             +---------------+     +---------------+
  |   CPU Core 0  | ... |   CPU Core 5  |             |   CPU Core 6  | ... |   CPU Core 9  |
  | [256x16 SRAM] |     | [256x16 SRAM] |             | [256x16 SRAM] |     | [256x16 SRAM] |
  | [RX/TX FIFOs] |     | [RX/TX FIFOs] |             | [RX/TX FIFOs] |     | [RX/TX FIFOs] |
  | [16-bit Tmr ] |     | [16-bit Tmr ] |             | [16-bit Tmr ] |     | [16-bit Tmr ] |
  +-------+-------+     +-------+-------+             +-------+-------+     +-------+-------+
          |                     |                             |                     |
          +----------+----------+                             +----------+----------+
                     |                                                   |
                     |       +---------------------------------+         |
                     +------>|   SHARED REGISTERS & CRC-32     |<--------+
                     |       | SHARED_0..3 (0x9..0xC, stall)   |         |
                     |       | CRC_DATA (0xD) / CRC_CTRL (0xE) |         |
                     |       +---------------------------------+         |
                     v                                                   v
                [uio[3:0]]                                          [uio[7:4]]
            (Cores 0-5 Pin Bus)                                 (Cores 6-9 Pin Bus)
```

### Pin Breakdown (24 User I/O Pins)
1. **`ui_in[7:0]` (8 Input Pins):**
   - `ui_in[0]`: SPI `CS`
   - `ui_in[1]`: SPI `SCLK`
   - `ui_in[2]`: SPI `MOSI` / Two-Wire Debug `DIN`
   - `ui_in[3]`: Two-Wire Debug `SCLK`
   - `ui_in[7:4]`: Unused (tied off via `_unused_ui_inputs`)
2. **`uo_out[7:0]` (8 Output Pins):**
   - `uo_out[0]`: SPI `MISO`
   - `uo_out[1]`: Global Host `INTERRUPT` (`(|core_tx_overrun_vec) | (|(~core_rx_empty)) | (|(~core_tx_empty))`)
   - `uo_out[6:2]`: Unused (tied to `5'b00000`)
   - `uo_out[7]`: Two-Wire Debug Serial Output (`DBG_DOUT`)
3. **`uio[7:0]` (8 Bidirectional Pins, Split by Core Cluster):**
   - `uio[3:0]`: Primary 4-bit Protocol Bus shared across **Cores 0–5** (`core_pin_dir[0..5]` / `core_pin_out[0..5]`)
   - `uio[7:4]`: Secondary 4-bit Protocol Bus shared across **Cores 6–9** (`core_pin_dir[6..9]` / `core_pin_out[6..9]`)
