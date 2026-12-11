# Protocol Emulator ISA Specification (`v2-sram-10core`)

The **v2 SRAM** ISA uses a fixed-width **16-bit unified instruction format** stored in ten dedicated `256 x 16` synchronous SRAM macros (`512 Bytes` per core, `5,120 Bytes` total across Cores 0–9), executed by a **2-stage `IF -> EX` pipelined 8-bit accumulator CPU** ([`src/cpu_core.v`](src/cpu_core.v)).

---

## 1. Unified 16-Bit Instruction Word & Execution Timing

```text
 15   12 11    8 7                     0
+-------+-------+-----------------------+
|opcode |  op1  |         imm8          |
+-------+-------+-----------------------+
  4-bit   4-bit          8-bit
```

* **Throughput:** **1 clock cycle per non-branching instruction** (`IF` fetches `pc_if` while `EX` executes `inst_word` from the prior cycle).
* **Taken Branches (`JMP`, `JMPNZ` with `Z=0`, `JMPC` with `C=1`):** Take **2 clock cycles** (`flush_ex` injects a 1-cycle `NOP` bubble while the SRAM fetches the 8-bit target address `imm8`).
* **Hardware Stalls (`mem_stall`):** A core freezes cleanly using an internal 1-instruction skid buffer (`skid_inst`) until the target peripheral clears the stall condition, consuming 0 extra instructions.

---

## 2. Register & Memory-Mapped I/O Space (`op1 = 0x0 .. 0xF`)

Every data register is **8 bits wide** (pin registers expose 4 physical pins per core).

| Address | Mnemonic | Access | Hardware Behavior |
| :---: | :--- | :--- | :--- |
| `0x0` | **`ACC`** | R / Internal | Primary 8-bit ALU accumulator (`ADD`, `SUB`, `AND`, `XOR`, `SHR`, `SHL`). `STORE 0x0` is a no-op; `LOAD 0x0` refreshes `flag_zero`. |
| `0x1` | **`B`** | R / W | Secondary 8-bit ALU operand register (`LOADIB imm8` also writes `B`). |
| `0x2` | **`R2`** | R / W | Private 8-bit scratch register. |
| `0x3` | **`R3`** | R / W | Private 8-bit scratch register. |
| `0x4` | **`TX_FIFO`** | Write | Pushes `ACC` to this core's 8-byte TX FIFO (read by SPI `0x20..0x29`). **Stalls if `tx_full` (`tx_overrun_k` latches `1`).** |
| `0x5` | **`RX_FIFO`** | Read | Pops 1 byte from this core's 8-byte RX FIFO (written by SPI `0x10..0x19`). **Stalls if `rx_empty`.** |
| `0x6` | **`PIN_STATE`** | Read | Reads `{4'b0000, uio_in[3:0]}` (Cores 0–5) or `{4'b0000, uio_in[7:4]}` (Cores 6–9). |
| `0x7` | **`TIMER_L`** | R / W | **Write:** Sets `count[7:0] = ACC`, clears `count[15:8]`, starts countdown.<br>**Read:** Returns `count[7:0]`; **stalls until `timer_zero == 1`**. |
| `0x8` | **`FLAGS` / `TIMER_H`** | R / W | **Write (`TIMER_H`):** Sets `count[15:8] = ACC` and starts 16-bit countdown.<br>**Read (`FLAGS`):** `{1'b0, overrun_flag, 4'b0000, flag_carry, flag_zero}`. Reading `0x8` clears `tx_overrun_k`. |
| `0x9` | **`SHARED_0`** | R / W | Global shared pipeline register 0. **Stalls read if `!shared_valid[0]`; reading clears valid bit.** |
| `0xA` | **`SHARED_1`** | R / W | Global shared pipeline register 1. **Stalls read if `!shared_valid[1]`; reading clears valid bit.** |
| `0xB` | **`SHARED_2`** | R / W | Global shared pipeline register 2. **Stalls read if `!shared_valid[2]`; reading clears valid bit.** |
| `0xC` | **`SHARED_3`** | R / W | Global shared pipeline register 3. **Stalls read if `!shared_valid[3]`; reading clears valid bit.** |
| `0xD` | **`CRC_DATA`** | R / W | **Write:** Feeds `ACC` into [`sarvatrika_chakriya_punaravritti`](src/sarvatrika_chakriya_punaravritti.v).<br>**Read:** Immediately returns selected remainder byte `crc_result_byte` (non-stalling). |
| `0xE` | **`CRC_CTRL` / `SHARED_5`** | R / W | **Write:** `ACC[1:0]` selects CRC output slice `0..3`; `ACC[2]=1` re-seeds CRC (also updates `shared_reg[5]`).<br>**Read:** Returns `shared_reg[5]` (stalls if `!shared_valid[5]`). |
| `0xF` | **`PIN_DIR`** | R / W | **Write:** Sets per-core 4-bit direction mask `pin_dir[3:0] <= ACC[3:0]` (`1`=output, `0`=input).<br>**Read:** Returns `{pin_state[3:0], pin_dir[3:0]}`. |

> **Shared-Register & CRC Write Arbitration:** Simultaneous multi-core writes to `SHARED_0..3` (`0x9..0xC`, and `shared_reg[5]` at `0xE`) and the CRC accelerator ports `CRC_DATA` (`0xD`) / `CRC_CTRL` (`0xE`) all resolve with fixed priority **Core 9 > Core 8 > ... > Core 0** (`c_idx = 0..9` / `idx = 0..9` loops in [`src/tt_um_protocol_emulator.v`](src/tt_um_protocol_emulator.v)).
> **Shared-Register Contract (`SHARED_0..3`):** (1) Simultaneous writes resolve to the highest-index core (`Core 9 > ... > Core 0`); (2) Simultaneous reads of a valid register both succeed without stalling and clear `shared_valid` on the next clock; (3) Concurrent write + read updates `shared_reg` and keeps `shared_valid = 1` (write takes precedence over read-clear); (4) Reading an empty register stalls the consumer (`mem_stall`) even if the producer is halted; (5) Reset clears all `shared_reg` and `shared_valid` state. Verified in [`verif/tb_shared_reg_edge_cases.v`](verif/tb_shared_reg_edge_cases.v).

---

## 3. Universal Arbitrary CRC-32 Accelerator (`sarvatrika_chakriya_punaravritti`)

* **Host Control Plane (`0x60`–`0x6E` over SPI):**
  * `0x60`: Width `vistara_panjika[4:0]` (5-bit register, supporting `1–31` bits)
  * `0x61..0x64`: Polynomial `P[31:0]` (bytes 0–3)
  * `0x65..0x68`: Initial seed `I[31:0]` (bytes 0–3)
  * `0x69..0x6C`: XOR-out mask `X[31:0]` (bytes 0–3)
  * `0x6D`: Reflection flags (`bit 0 = RefIn`, `bit 1 = RefOut`)
  * `0x6E`: Software re-seed trigger
* **CPU Data Plane:** `STORE CRC_DATA` (`0xD`) absorbs 1 byte per cycle into the 4-cycle pipelined Galois LFSR (`pravishti_panjika` input register -> `madhyama_sthiti_panjika` bits 0–3 -> `chakriya_sthiti_panjika` bits 4–7 -> registered `nirgama_shesha_datta`); `STORE CRC_CTRL` (`0xE`) selects byte slice `0..3`; `LOAD CRC_DATA` (`0xD`) reads the reflected/XORed output byte.

---

## 4. Instruction Set Summary (`16` Opcodes)

| Opcode | Mnemonic | Encoding (`[15:12] [11:8] [7:0]`) | Operation | Flags Updated |
| :---: | :--- | :--- | :--- | :--- |
| `0x0` | **`ADD`** | `0000 xxxx xxxxxxxx` | `ACC = ACC + B` | `Z`, `C` |
| `0x1` | **`SUB`** | `0001 xxxx xxxxxxxx` | `ACC = ACC - B` | `Z`, `C` (borrow) |
| `0x2` | **`AND`** | `0010 xxxx xxxxxxxx` | `ACC = ACC & B` | `Z` |
| `0x3` | **`XOR`** | `0011 xxxx xxxxxxxx` | `ACC = ACC ^ B` | `Z` |
| `0x4` | **`SHR`** | `0100 xxxx xxxxxxxx` | `{ACC, C} = {1'b0, ACC[7:0]}` | `Z`, `C` (`ACC[0]`) |
| `0x5` | **`SHL`** | `0101 xxxx xxxxxxxx` | `{C, ACC} = {ACC[7:0], 1'b0}` | `Z`, `C` (`ACC[7]`) |
| `0x6` | **`NOP`** | `0110 xxxx xxxxxxxx` | No operation (1 cycle) | None |
| `0x7` | **`LOADIB imm8`** | `0111 0000 imm8` | `B = imm8` | None |
| `0x8` | **`SET0 pin`** | `1000 pin  00000000` | `pin_out[pin[1:0]] = 1'b0` | None |
| `0x9` | **`SET1 pin`** | `1001 pin  00000000` | `pin_out[pin[1:0]] = 1'b1` | None |
| `0xA` | **`LOADI imm8`** | `1010 0000 imm8` | `ACC = imm8` | `Z` |
| `0xB` | **`LOAD addr`** | `1011 addr 00000000` | `ACC = mem[addr]` | `Z` |
| `0xC` | **`STORE addr`** | `1100 addr 00000000` | `mem[addr] = ACC` | None |
| `0xD` | **`JMP target`** | `1101 0000 target` | `pc_if = target` (1-cycle flush) | None |
| `0xE` | **`JMPNZ target`** | `1110 0000 target` | If `Z == 0`: `pc_if = target` | None |
| `0xF` | **`JMPC target`** | `1111 0000 target` | If `C == 1`: `pc_if = target` | None |
