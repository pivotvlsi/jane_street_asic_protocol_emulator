# USB 1.1 Low-Speed (1.5 Mbps) TX Architecture (`v2-sram-10core`)

To support USB 1.1 Low-Speed (`1.5 Mbps`) transmission on the **10-Core Pipelined SRAM Protocol Emulator** at **50 MHz**, TX serializing, dynamic bit-stuffing, and NRZI line encoding are pipelined across **3 cores** (for example Cores `3 -> 2 -> 1` on `uio[3:0]`), leaving 7 other cores available for USB RX or concurrent upper-bus (`uio[7:4]`) protocols.

At `50 MHz`, a `1.5 Mbps` bit period is `33.33` clock cycles (`33` cycles/bit = ~1% timing error, inside the USB 1.1 Low-Speed `±1.5%` tolerance).

---

## Pipeline Topology

### Stage 1 — Serializer (e.g. Core 3)
* **Input:** `RX_FIFO` (`0x5`, host writes packet bytes).
* **Role:** Shifts bytes **LSB-first** and writes individual bit tokens to `SHARED_2` (`0xB`).

### Stage 2 — Bit Stuffer (e.g. Core 2)
* **Input:** `LOAD SHARED_2` (`0xB`, stalls automatically when empty).
* **Role:** Tracks consecutive `1` bits in `R2`; after 6 consecutive `1`s, injects a stuffed `0` bit downstream before resetting the counter.
* **Output:** Pushes stuffed bits to `SHARED_1` (`0xA`).

### Stage 3 — NRZI Encoder & Pin Driver (e.g. Core 1)
* **Input:** `LOAD SHARED_1` (`0xA`, stalls automatically when empty).
* **Role:** Encodes `0` -> toggle `J/K` state, `1` -> hold state, paced by `TIMER_L` (`0x7`) for 33-cycle bit boundaries.
* **Output:** Drives `D+` (`pin 0`) and `D-` (`pin 1`):
  * Low-Speed Idle (`J` state): `D- = 1`, `D+ = 0`
  * Low-Speed `K` state: `D- = 0`, `D+ = 1`
  * End of Packet (`SE0` + `J`): `D+ = 0, D- = 0` for 2 bit times (`66` cycles), then `J` state for 1 bit time (`33` cycles).

---

## SYNC Pattern & v2 Notes
* The USB SYNC pattern `K J K J K J K K` corresponds to `0x80` transmitted LSB-first in NRZI, prepended by the host in `RX_FIFO`.
* **v2 ISA Note:** In `v2-sram-10core`, `FLAGS` (`0x8`) holds `{1'b0, overrun_flag, 4'b0000, flag_carry, flag_zero}` (shared-valid bits are handled via hardware stalling on `LOAD SHARED_0..3` rather than exposed in `FLAGS`), so packet-end / EOP signaling should use an in-band token in the bit stream or `SHARED_3` (`0xC`) consumer stall rather than polling `FLAGS` for `SHARED_3_valid`.
