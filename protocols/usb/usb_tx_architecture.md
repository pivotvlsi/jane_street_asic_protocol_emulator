# USB 1.1 Low-Speed (1.5 Mbps) TX & RX Architecture (`v2-sram-10core`)

To support USB 1.1 Low-Speed (`1.5 Mbps`) on the **10-Core Pipelined SRAM Protocol Emulator** at **50 MHz**, TX is pipelined across **3 cores** (`usb_cpu3_tx_serializer.asm` -> `usb_cpu2_tx_stuffer.asm` -> `usb_cpu1_tx_nrzi.asm`) and RX is pipelined across **3 cores** (`usb_cpu4_rx_sampler.asm` -> `usb_cpu5_rx_decoder.asm` -> `usb_cpu0_rx_deserializer.asm`) on `uio[1:0]` (`Pin 0 = D+`, `Pin 1 = D-`).

At `50 MHz`, a `1.5 Mbps` bit period is `33.33` clock cycles (`33` cycles/bit = ~1% timing error, inside the USB 1.1 Low-Speed `±1.5%` tolerance).

---

## TX Pipeline Topology (`SHARED_0 -> SHARED_1`)

### Stage 1 — Serializer (`usb_cpu3_tx_serializer.asm`, Core 3)
* **Input:** `RX_FIFO` (`0x5`, host writes packet bytes; `0xFE` / `254` signals EOP).
* **Role:** Polls `LOAD FLAGS` (`0x8`) bit 2 (`LOADI 4; AND`) until `SHARED_0` is free, then shifts each data byte **LSB-first** (`SHR`) and writes bit tokens (`0` or `1`) to `SHARED_0` (`0x9`). When `RX_FIFO` yields `0xFE`, writes EOP token `2` to `SHARED_0`.
* **ISA usage:** Uses `LOADI` + `STORE B` for ALU bit-masking and counter decrements (and `LOADIB 254` for the EOP check).

### Stage 2 — Bit Stuffer (`usb_cpu2_tx_stuffer.asm`, Core 2)
* **Input:** Polls `LOAD FLAGS` (`0x8`) bit 2 (`LOADI 4; AND`) before reading `LOAD SHARED_0` (`0x9`, which clears `shared_valid[0]`).
* **Role:** Uses `R2` for the current token (`0`, `1`, or `2` = EOP) and `R3` as the consecutive `1`s counter. When `R3` reaches `6`, it waits for `SHARED_1` to be free (`LOAD FLAGS` bit 3, `LOADI 8; AND`), pushes a stuffed `0` to `SHARED_1` (`0xA`), resets `R3`, and then forwards the `1`. On `0` or EOP (`2`), it resets `R3` and forwards the token.
* **Output:** Pushes stuffed bits / EOP token (`2`) to `SHARED_1` (`0xA`) using `LOADI` + `STORE B` for comparisons/increments.

### Stage 3 — NRZI Encoder & Pin Driver (`usb_cpu1_tx_nrzi.asm`, Core 1)
* **Input:** Polls `LOAD FLAGS` (`0x8`) bit 3 (`LOADI 8; AND`) before reading `LOAD SHARED_1` (`0xA`).
* **Role:** Maintains NRZI line state in `R2` (`0 = J`, `1 = K`): `0` toggles `R2` (`XOR` with `1`), `1` holds state, and `2` triggers the EOP sequence (`SE0` for two `TIMER_L = 21` intervals followed by `J` for one `TIMER_L = 21` interval). Bit pacing uses `TIMER_L = 15` (`0x7`) plus loop overhead for 33-cycle bit boundaries.
* **Output:** Drives `D+` (`pin 0`) and `D-` (`pin 1`):
  * Low-Speed Idle (`J` state): `D- = 1`, `D+ = 0`
  * Low-Speed `K` state: `D- = 0`, `D+ = 1`
  * End of Packet (`SE0` + `J`): `D+ = 0, D- = 0` for 2 bit times (`TIMER_L = 21` × 2), then `J` state for 1 bit time (`TIMER_L = 21`).

---

## RX Pipeline Topology (`SHARED_2 -> SHARED_3`)

The 3-core USB RX pipeline uses blocking `LOAD SHARED_*` reads (without `LOAD FLAGS` polling):

1. **Line Sampler (`usb_cpu4_rx_sampler.asm`, Core 4):** Polls `PIN_STATE` (`uio[1:0]`) for Idle `J` (`0b10`) followed by SOP `K` (`0b01`), center-aligns and samples at 33-cycle intervals (`TIMER_L = 14` + 19 loop cycles), and pushes `0` (`J`), `1` (`K`), or `2` (`SE0`/EOP) to `SHARED_2` (`0xB`).
2. **NRZI Decoder & Bit Unstuffer (`usb_cpu5_rx_decoder.asm`, Core 5):** Reads `SHARED_2` (hardware-stalls until valid), tracks previous state in `R2` and consecutive `1`s in `R3` (dropping a `0` after 6 consecutive `1`s), and pushes clean payload bits (`0`/`1`) or EOP (`2`) to `SHARED_3` (`0xC`).
3. **Deserializer & CRC Feeder (`usb_cpu0_rx_deserializer.asm`, Core 0):** Reads `SHARED_3` (hardware-stalls until valid), assembles 8-bit bytes **LSB-first** into `R2` (restarting on EOP token `2`), and writes completed bytes to both `CRC_DATA` (`0xD`) and `TX_FIFO` (`0x4`).

---

## SYNC Pattern & v2 Notes
* The USB SYNC pattern `K J K J K J K K` corresponds to `0x80` transmitted LSB-first in NRZI, prepended by the host in `RX_FIFO`.
* **v2 ISA Note:** While the three TX `.asm` files poll `LOAD FLAGS` (`0x8`) bits 2 and 3 (`LOADI 4` / `LOADI 8`) for `SHARED_0`/`SHARED_1` valid status, in `v2-sram-10core` `FLAGS` (`0x8`) returns `{1'b0, overrun_flag, 4'b0000, flag_carry, flag_zero}` (bits `[3:2]` are always `0`) and `LOAD SHARED_0..3` hardware-stalls automatically when `!shared_valid[i]` (as used in the RX pipeline `usb_cpu0/4/5`). Therefore, on v2 hardware, blocking `LOAD SHARED_0..1` replaces `LOAD FLAGS` bit-2/3 polling for consumer synchronization.
