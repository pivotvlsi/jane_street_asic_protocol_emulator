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

This classifies opcodes 0xD, 0xE, and 0xF as jump instructions, matching the ISA implemented in `cpu_core.v`:

| Opcode | Instruction | Type |
|--------|-------------|------|
| 0x0 | `ADD` | ALU: `acc <= acc + b_reg` (updates `flag_carry`, `flag_zero`) |
| 0x1 | `SUB` | ALU: `acc <= acc - b_reg` (updates `flag_carry`, `flag_zero`) |
| 0x2 | `AND` | ALU: `acc <= acc & b_reg` (updates `flag_zero`) |
| 0x3 | `XOR` | ALU: `acc <= acc ^ b_reg` (updates `flag_zero`) |
| 0x4 | `SHR` | Logical shift right 1 bit (`flag_carry <= acc[0]`, updates `flag_zero`) |
| 0x5 | `SHL` | Shift left 1 bit (`flag_carry <= acc[7]`, updates `flag_zero`) |
| 0x6 | `NOP` | No-op (`16'h6000` is also injected as the pipeline bubble) |
| 0x7 | `LOADIB` | Load immediate → auxiliary register (`b_reg <= imm8`) |
| 0x8 | `SET0` | Clear output pin (`pin_out[op1[1:0]] <= 1'b0`) |
| 0x9 | `SET1` | Set output pin (`pin_out[op1[1:0]] <= 1'b1`) |
| 0xA | `LOADI` | Load immediate → accumulator (`acc <= imm8`, updates `flag_zero`) |
| 0xB | `LOAD` | Load internal register (`op1` in `0x0`–`0x3`, `0x8`, `0xF`) or MMIO (`mem_rdata`) → `acc` |
| 0xC | `STORE` | Store `acc` → internal register (`op1` in `0x1`–`0x3`, `0xF`) or MMIO (`mem_wdata`) |
| 0xD | `JMP` | Unconditional jump → `imm8` |
| 0xE | `JZ` | Conditional jump → `imm8` (note: `cpu_core.v` checks `!flag_zero`, comment refers to `JMPNZ`) |
| 0xF | `JC` | Conditional jump → `imm8` (`flag_carry == 1`) |

> **Note:** Although `cpu_core.v` instantiates `decoder` (`dec`), `cpu_core.v` does **not** use `decoder.is_jump`; `take_branch` decodes `opcode == 4'hD`, `opcode == 4'hE && !flag_zero`, and `opcode == 4'hF && flag_carry` directly.

---

## 3. Pipeline Interaction

Although `decoder.v` computes `is_jump`, `cpu_core.v` does not consume `decoder.is_jump` and instead evaluates `take_branch` directly from `opcode` and the flags during the **EX** stage. When a branch is taken:

1. `pc_if` is loaded with `imm8` (the branch target from the instruction's lower 8 bits)
2. `flush_ex` is asserted for 1 cycle, inserting a NOP bubble while the target instruction is fetched from SRAM
3. If a `skid_inst` was latched (due to a prior `mem_stall`), the skid buffer is invalidated

The decoder is intentionally minimal — all ALU operation selection, MMIO routing, and flag updates are handled directly in `cpu_core.v`'s execute stage using the full opcode. The decoder's sole job is the branch/non-branch classification needed for pipeline control.
