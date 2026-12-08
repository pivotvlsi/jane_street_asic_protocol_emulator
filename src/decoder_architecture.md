# Architecture of `decoder.v`

**`decoder.v`** is a minimal combinational instruction decoder used by each [`cpu_core.v`](cpu_core.v) instance to classify opcodes for the 2-stage IF/EX pipeline.

---

## 1. Interface

| Port | Width | Direction | Description |
|------|-------|-----------|-------------|
| `opcode` | 4 | in | Upper 4 bits of the 16-bit instruction (`inst_word[15:12]`) |
| `is_jump` | 1 | out | High when the opcode is a branch/jump instruction |

---

## 2. Decode Logic

The decoder contains a single combinational assignment:

```verilog
assign is_jump = (opcode >= 4'hD);
```

This classifies opcodes 0xD, 0xE, and 0xF as jump instructions:

| Opcode | Instruction | Type |
|--------|-------------|------|
| 0x0 | `NOP` | No-op |
| 0x1 | `LOADI` | Load immediate → accumulator |
| 0x2 | `ADD` | ALU: accumulator += MMIO[op1] |
| 0x3 | `SUB` | ALU: accumulator -= MMIO[op1] |
| 0x4 | `AND` | ALU: accumulator &= MMIO[op1] |
| 0x5 | `OR` | ALU: accumulator \|= MMIO[op1] |
| 0x6 | `XOR` | ALU: accumulator ^= MMIO[op1] |
| 0x7 | `LOAD` | Load: accumulator ← MMIO[op1] |
| 0x8 | `STORE` | Store: MMIO[op1] ← accumulator |
| 0x9 | `SHL` | Shift left by `imm8[2:0]` |
| 0xA | `SHR` | Shift right by `imm8[2:0]` |
| 0xB | `LOADIB` | Load immediate → auxiliary register |
| 0xC | `ADDIB` | Add immediate to auxiliary register |
| 0xD | `JMP` | Unconditional jump → `imm8` |
| 0xE | `JMPNZ` | Jump if not zero (`flag_zero == 0`) |
| 0xF | `JMPC` | Jump if carry (`flag_carry == 1`) |

---

## 3. Pipeline Interaction

The `is_jump` output is consumed by `cpu_core.v` during the **EX** stage to determine whether the current instruction triggers a branch. When a branch is taken:

1. `pc_if` is loaded with `imm8` (the branch target from the instruction's lower 8 bits)
2. `flush_ex` is asserted for 1 cycle, inserting a NOP bubble while the target instruction is fetched from SRAM
3. If a `skid_inst` was latched (due to a prior `mem_stall`), the skid buffer is invalidated

The decoder is intentionally minimal — all ALU operation selection, MMIO routing, and flag updates are handled directly in `cpu_core.v`'s execute stage using the full opcode. The decoder's sole job is the branch/non-branch classification needed for pipeline control.
