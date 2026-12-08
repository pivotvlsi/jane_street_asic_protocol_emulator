# Architecture of `dvitantri_shodhana.v` (Two-Wire Debug Controller)

**`dvitantri_shodhana`** (Sanskrit: "two-wire investigation") is a serial debug controller supporting all 10 CPU cores. It enables an external host (via the Pico bridge or any GPIO master) to halt, resume, and inspect core registers over a minimal 2-wire + 1-wire protocol mapped to TinyTapeout I/O pins.

---

## 1. Wire Protocol

| Pin | TT Signal | Direction | Function |
|-----|-----------|-----------|----------|
| Debug clock | `ui_in[3]` | in | `shodhana_ghatika` — serial clock, active edges drive the frame |
| Debug data in | `ui_in[2]` | in | `shodhana_nivesha` — serial command bits, sampled on rising edge |
| Debug data out | `uo_out[7]` | out | `shodhana_nirgama` — serial response bits, shifted out on falling edge |

All inputs are double-synchronised to the system clock to prevent metastability.

---

## 2. Frame Format

Each command frame is **16 bits**, shifted in MSB-first on rising edges of `shodhana_ghatika`:

```text
Bit:  [15:14]  [13:10]       [9:6]           [5:1]      [0]
      Command  Core ID (0-9)  Register Addr   Reserved   Halt/Resume
```

| Command [15:14] | Name | Action |
|------------------|------|--------|
| `00` | NOP / PING | Returns `0xAAAA` — used for link liveness check |
| `01` | HALT / RESUME | Sets `virama_sanketa[core_id]` to bit [0]: 1 = halt, 0 = resume. Returns the 10-bit halt vector. |
| `10` | READ_REG | Selects core `[13:10]`, register `[9:6]`. Returns the 8-bit register value (zero-extended to 16 bits). |
| `11` | READ_PC | Selects core `[13:10]`. Returns the 8-bit program counter (zero-extended to 16 bits). |

The 16-bit response is shifted out MSB-first on falling edges of `shodhana_ghatika`, interleaved with the command input.

---

## 3. Readable Registers

The register address `panjika_sanketa` selects which core register to return for READ_REG:

| Address | Register | Description |
|---------|----------|-------------|
| 0x0 | `sanchayaka_datta` | Accumulator (ACC) |
| 0x1 | `sahayaka_datta` | Auxiliary register (AUX) |
| 0x8 | `dhvaja_datta` | Flags register |
| 0xE | `pin_disha_datta` | Pin direction register |
| 0xF | `pin_nirgama_datta` | Pin output register |
| Others | `samanya_panjika` | General-purpose register at the given address |

For READ_PC (command `11`), `ganaka_sanketa_0` (the 8-bit PC) is returned regardless of the register address field.

---

## 4. State Machine

The controller uses a simple 5-bit counter (`ganana_anka`) that counts rising edges from 0 to 15:

1. **Bit 0–14 (rising edge):** Shift `nivesha_samakalika_2` into `adesha_panjika` (command register), left-shifting.
2. **Bit 15 (rising edge):** The 16th bit completes the frame. The command field `adesha_panjika[14:13]` (shifted by one due to the shift-then-decode timing) selects the action:
   - **HALT/RESUME:** Updates the per-core halt bit in `virama_sanketa`. Loads the full halt vector into `nirgama_panjika`.
   - **READ_REG:** Latches `sansadhaka_kramanka` (core ID) and `panjika_sanketa` (register address). The combinational mux `shodhana_parinama` selects the register value. Loads it into `nirgama_panjika`.
   - **READ_PC:** Latches core ID. Loads the PC value into `nirgama_panjika`.
   - **NOP:** Loads `0xAAAA` into `nirgama_panjika`.
3. **Falling edges:** Shift `nirgama_panjika[15]` out to `shodhana_nirgama`, then left-shift the register.

The counter resets to 0 after bit 15, ready for the next frame.

---

## 5. Halt Mechanism

The 10-bit `virama_sanketa` output connects to each core's `shodhana_virama` (debug halt) input. When a core's halt bit is set:

- The pipeline freezes: `inst_ren` goes low, `pc_if` stops incrementing
- All register state is preserved — the debug controller can then read any register cleanly
- Resuming clears the halt bit and the pipeline continues from where it stopped

---

## 6. Host Interface

The reference host implementation is [`bridge/bridge_pico.py`](../bridge/bridge_pico.py), a MicroPython script running on a Raspberry Pi Pico. It bit-bangs the debug clock and data lines over GPIO, providing a USB-serial command interface (`PING`, `HALT`, `READ_CORE <id>`, `RESUME`).
