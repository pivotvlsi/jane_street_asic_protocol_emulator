# Architecture and Understanding of `timer.v`

[`timer.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/timer.v) implements a per-core **16-bit countdown timer** (`10` instances, one inside each `core_gen[k]` block of [`tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v)). It is exposed through two 8-bit MMIO addresses: `TIMER_L` (`0x7`) and `TIMER_H` (`0x8`).

---

## 1. Setting an 8-Bit Delay (`TIMER_L` = `0x7`)
When a core writes `ACC` to `TIMER_L` (`we_l == 1`):
1. `count[7:0] <= wdata`
2. `count[15:8] <= 8'h00` (auto-clears the upper byte)
3. `running <= 1` (immediately starts counting down on subsequent cycles)

## 2. Setting a 16-Bit Delay (`TIMER_H` = `0x8`)
For delays longer than 255 clock cycles:
1. Write the low byte to `TIMER_L` (`0x7`).
2. Write the high byte to `TIMER_H` (`0x8`, `we_h == 1`), which loads `count[15:8] <= wdata` while preserving `count[7:0]` and sets `running <= 1`.

*(Note: Address `0x8` is dual-mapped — `STORE 0x8` writes `TIMER_H`, whereas `LOAD 0x8` reads the internal `FLAGS` register and clears `tx_overrun_k`.)*

## 3. Countdown & Hardware Stalling
While `running && count > 0`, `count` decrements by 1 every clock cycle (`clk`) and clears `running <= 0` when `count == 0`.
* **`rdata_l`:** Returns `count[7:0]`.
* **`is_zero`:** High iff `count == 16'd0`.
* **Zero-Jitter Wait:** In [`tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v#L252), executing `LOAD TIMER_L` asserts `mem_stall_k` whenever `!timer_zero`, freezing the requesting core's pipeline until `count == 0`.
