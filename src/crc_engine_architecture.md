# Architecture of `sarvatrika_chakriya_punaravritti.v` (Universal CRC Engine)

**`sarvatrika_chakriya_punaravritti`** (Sanskrit: "universal cyclic recurrence") is a fully configurable hardware CRC engine supporting any polynomial up to CRC-32. It is instantiated once in [`tt_um_protocol_emulator.v`](tt_um_protocol_emulator.v) and shared across all 10 cores via the SPI slave interface.

---

## 1. Key Capabilities

- **Any polynomial** up to 31 bits wide (`vistara_panjika` is `reg [4:0]`, supporting `1..31` bits — e.g., CRC-5, CRC-7, CRC-8, CRC-12, CRC-16, CRC-24; the internal datapath is `[31:0]`-wide)
- **Configurable** initial seed, XOR-out mask, input/output bit reflection
- **Two-stage pipelined** LFSR: processes one full byte (8 bits) every 2 clock cycles
- **SPI-preloaded** configuration registers — the host sets up the CRC parameters before core execution begins

---

## 2. Interface

| Port | Width | Dir | Sanskrit Name | Description |
|------|-------|-----|---------------|-------------|
| `clk`, `rst_n` | 1 | in | — | Clock and async reset |
| Config write enable | 1 | in | `vinyasa_lekhana_sanketa` | SPI preload write strobe |
| Config register select | 4 | in | `vinyasa_panjika_sanketa` | Selects which config register to write (0x0–0xE) |
| Config write data | 8 | in | `vinyasa_datta_nivesha` | Byte to write into the selected config register |
| Data input | 8 | in | `pravishti_datta_nivesha` | Byte to feed into the CRC computation |
| Data write enable | 1 | in | `pravishti_lekhana_sanketa` | Strobe: feed one byte into the LFSR pipeline |
| Reset command | 1 | in | `punahprarambha_adesha` | Reload the LFSR state from the initial seed register |
| Output byte select | 2 | in | `nirgama_bhaga_sanketa` | Selects which byte of the 32-bit remainder to read (0–3) |
| CRC output | 8 | out | `nirgama_shesha_datta` | Selected byte of the final CRC remainder (registered) |

---

## 3. Configuration Registers

Loaded byte-by-byte via the SPI preload interface before core execution:

| Address | Sanskrit Name | Description | Reset Default |
|---------|---------------|-------------|---------------|
| 0x0 | `vistara_panjika` | CRC width in bits (5-bit, max 32) | 16 |
| 0x1–0x4 | `bhajaka_bahupada_panjika` | Generator polynomial (32-bit, LSB-first) | 0x00008005 (CRC-16/USB) |
| 0x5–0x8 | `prarambhika_beeja_panjika` | Initial seed value (32-bit) | 0x0000FFFF |
| 0x9–0xC | `utkrama_avarana_panjika` | XOR-out mask (32-bit) | 0x00000000 |
| 0xD | `pratibimba_nivesha_dhvaja` / `pratibimba_nirgama_dhvaja` | Bit [0]: reflect input, Bit [1]: reflect output | Both enabled |
| 0xE | — | Writing to 0xE triggers a CRC reset (reloads seed) | — |

---

## 4. Pipeline Architecture

The CRC engine uses **3 pipeline register stages** followed by a **registered output stage** (**4 clock cycles total** from `pravishti_lekhana_sanketa` assertion to updated `nirgama_shesha_datta`), splitting the 8-bit LFSR update into two 4-bit combinational halves:

```text
  Input byte (prayukta_nivesha)
        │
        ▼
  [Stage 0] ──► pravishti_panjika / pravishti_vaidha_panjika (input isolation reg)
        │
        ▼  (LFSR bits 0..3: pravishti_panjika[7:4])
  [Stage 1] ──► madhyama_sthiti_panjika / madhyama_datta_panjika / madhyama_vaidha_dhvaja
        │
        ▼  (LFSR bits 4..7: madhyama_datta_panjika[3:0])
  [Stage 2] ──► chakriya_sthiti_panjika (32-bit CRC state reg)
        │
        ▼  (XOR-out + optional reflect + byte-select mux)
  [Output]  ──► nirgama_shesha_datta (registered output byte)
```

1. **Stage 0 (`pravishti_panjika`, `pravishti_vaidha_panjika`):** Registers the optionally bit-reflected input byte (`prayukta_nivesha`) and write strobe (`pravishti_lekhana_sanketa`), isolating the CPU decode/store path from the LFSR combinational chain.
2. **Stage 1 (`madhyama_sthiti_panjika`, `madhyama_datta_panjika`, `madhyama_vaidha_dhvaja`):** Computes the first 4 LFSR steps (`pravishti_panjika[7]` down to `pravishti_panjika[4]`) combinationally from `chakriya_sthiti_panjika` and latches the intermediate 32-bit state along with the remaining nibble `pravishti_panjika[3:0]`.
3. **Stage 2 (`chakriya_sthiti_panjika`):** Computes the remaining 4 LFSR steps (`madhyama_datta_panjika[3]` down to `madhyama_datta_panjika[0]`) combinationally and updates the 32-bit CRC state register (or reloads `prarambhika_beeja_panjika` when `punahprarambha_svikarana` is asserted).
4. **Registered Output (`nirgama_shesha_datta`):** Applies `utkrama_avarana_panjika` XOR-out, optional `pratibimba_nirgama_dhvaja` bit reflection, and the `nirgama_bhaga_sanketa` byte-slice mux combinationally, then registers the resulting byte on the clock edge.

**Latency:** 3 cycles from `pravishti_lekhana_sanketa` assertion to `chakriya_sthiti_panjika` update (Stage 0 → Stage 1 → Stage 2), plus 1 cycle for the registered output `nirgama_shesha_datta` (**4 cycles total**).

### LFSR computation

Each bit step evaluates: if the MSB of the current state XORed with the input bit is 1, shift left and XOR with the polynomial; otherwise just shift left. This is the standard bit-serial LFSR with configurable width via `vistara_panjika`.

### Bit reflection

When `pratibimba_nivesha_dhvaja` is set, input bytes are bit-reversed before entering the LFSR (required by CRC-16/USB, CRC-32, etc.). When `pratibimba_nirgama_dhvaja` is set, the final remainder is bit-reversed before output.

---

## 5. Output Byte Selection

The 32-bit CRC remainder is XORed with `utkrama_avarana_panjika`, optionally bit-reflected, then sliced into 4 bytes. The core selects which byte to read via `nirgama_bhaga_sanketa`:

| Select | Byte |
|--------|------|
| 0 | Remainder[7:0] |
| 1 | Remainder[15:8] |
| 2 | Remainder[23:16] |
| 3 | Remainder[31:24] |

---

## 6. Protocol Usage

Firmware programs configure the CRC engine via SPI before execution, then feed protocol data bytes through it. For example, USB CRC-5 and CRC-16 use different polynomials and widths — the host reconfigures between protocol segments. The CRC remainder is read back through the core's MMIO interface for appending to transmitted frames or verifying received frames.
