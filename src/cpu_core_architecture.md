# Architecture and Understanding of `cpu_core.v`

**`cpu_core.v`** is the 2-stage pipelined (`IF -> EX`) 8-bit accumulator processor instantiated 10 times (`Core 0` through `Core 9`) inside [`tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v). Each core fetches unified 16-bit instructions from its own `256 x 16` synchronous SRAM (`RM_IHPSG13_1P_256x16_c2_bm_bist`).

---

## 1. Unified 16-Bit Instruction Format & 2-Stage Pipeline

Every instruction occupies a single fixed **16-bit** word:

```text
[15:12] opcode   (4-bit opcode, 0x0 .. 0xF)
[11:8]  op1      (4-bit MMIO register address or 2-bit pin index op1[1:0])
[7:0]   imm8     (8-bit immediate for LOADI/LOADIB, or 8-bit branch target for JMP/JMPNZ/JMPC)
```

### Fetch (`IF`) -> Execute (`EX`) Pipeline
* **Instruction Fetch (`IF`):** Driven by `pc_if` (`pc = pc_if`), enabled via `inst_ren = run && !shodhana_virama && !mem_stall`. Because the synchronous SRAM delivers `inst_word` one clock cycle after `pc_if` is presented, `EX` consumes `inst_word` on the following cycle (`pc_ex`).
* **Branch Bubble (`flush_ex`):** Taken branches (`JMP`, `JMPNZ` when `flag_zero == 0`, `JMPC` when `flag_carry == 1`, decoded in [`decoder.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/decoder.v)) load `pc_if <= imm8` and assert `flush_ex <= 1'b1` for 1 cycle while the target instruction is fetched from SRAM (`active_inst = 16'h6000` `NOP`).
* **Stall Skid Buffer (`skid_valid`, `skid_inst`):** When `mem_stall` is asserted in `EX`, `inst_ren` drops low so `pc_if` freezes and `inst_word` from the already-issued fetch is latched once into `skid_inst` (`skid_valid <= 1'b1`). When `mem_stall` clears, `EX` executes `skid_inst` without losing or re-fetching the in-flight instruction.
* **Reset & Debug Halt:** While `!run` (internal synchronizer / reset), the pipeline resets `pc_if`, `pc_ex`, `flush_ex <= 1'b1`, and `skid_valid <= 1'b0`. When `shodhana_virama` (`dbg_halt[k]`) is high, all pipeline and register state freezes in place so [`dvitantri_shodhana.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/dvitantri_shodhana.v) can inspect registers cleanly.

---

## 2. Internal Registers vs. Memory-Mapped Peripherals

`cpu_core.v` partitions the 4-bit `LOAD`/`STORE` address space (`0x0..0xF`) via `is_internal_reg(op1)`:

```verilog
function is_internal_reg(input [3:0] addr);
    begin
        is_internal_reg = (addr <= 4'h3) || (addr == 4'h8) || (addr == 4'hF);
    end
endfunction
```

* **Internal Registers (`is_internal_reg == 1`):**
  * `0x0`: `ACC` (8-bit primary accumulator)
  * `0x1`: `B` (8-bit secondary operand register)
  * `0x2`: `R2` (8-bit scratchpad register)
  * `0x3`: `R3` (8-bit scratchpad register)
  * `0x8` (`FLAGS` / `TIMER_H`): Read returns `{1'b0, overrun_flag, 4'b0000, flag_carry, flag_zero}` (and asserts `mem_re` to clear `tx_overrun_k`); write asserts `mem_we` to load `TIMER_H` in [`timer.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/timer.v)
  * `0xF` (`PIN_DIR`): 4-bit per-core direction register (`pin_dir[3:0]`); read returns `{pin_state, pin_dir}`
* **External Peripherals (`is_internal_reg == 0`):**
  * `0x4`: `TX_FIFO` (write)
  * `0x5`: `RX_FIFO` (read)
  * `0x6`: `PIN_STATE` (`{4'b0, pin_state[3:0]}`)
  * `0x7`: `TIMER_L` (read/write)
  * `0x9..0xC`: `SHARED_0..SHARED_3` (inter-core shared pipeline registers)
  * `0xD`: `CRC_DATA` (write feeds CRC engine; read returns selected CRC byte slice `crc_result_byte`)
  * `0xE`: `CRC_CTRL` / `SHARED_5` (write updates CRC slice/reseed and `shared_reg[5]`; read returns `shared_reg[5]`)

---

## 3. Execution & Hardware Stalling

* **ALU Ops (`0x0..0x5`):** Single-cycle 8-bit `ADD` (`0x0`), `SUB` (`0x1`), `AND` (`0x2`), `XOR` (`0x3`), `SHR` (`0x4`), `SHL` (`0x5`) operating on `acc` and `b_reg`, updating `flag_zero` and `flag_carry` (on `ADD`, `SUB`, `SHR`, `SHL`).
* **Immediates & Pin Ops:** `NOP` (`0x6`), `LOADIB imm8` (`0x7` -> `b_reg <= imm8`), `SET0 pin` (`0x8` -> `pin_out[op1[1:0]] <= 1'b0`), `SET1 pin` (`0x9` -> `pin_out[op1[1:0]] <= 1'b1`), `LOADI imm8` (`0xA` -> `acc <= imm8`, updates `flag_zero`).
* **Hardware Stalling (`mem_stall`):** [`tt_um_protocol_emulator.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/tt_um_protocol_emulator.v) freezes the requesting core whenever a peripheral is not ready:
  * `LOAD RX_FIFO` (`0x5`) while `core_rx_empty[k]` is high
  * `LOAD TIMER_L` (`0x7`) while `!timer_zero`
  * `LOAD SHARED_0..3` (`0x9..0xC`) while `!shared_valid[0..3]`
  * `LOAD 0xE` (`SHARED_5`) while `!shared_valid[5]`
  * `STORE TX_FIFO` (`0x4`) while `tx_full` is high (also latches `tx_overrun_k`)
