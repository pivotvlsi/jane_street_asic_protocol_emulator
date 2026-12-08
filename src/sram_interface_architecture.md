# Architecture of SRAM Interface (`sram_bb.v` + Top-Level Instantiation)

The design uses 10 instances of the IHP `RM_IHPSG13_1P_256x16_c2_bm_bist` single-port SRAM macro — one per CPU core. [`sram_bb.v`](sram_bb.v) provides the black-box declaration for synthesis, while [`tt_um_protocol_emulator.v`](tt_um_protocol_emulator.v) handles instantiation and bus arbitration.

---

## 1. SRAM Macro Specification

| Parameter | Value |
|-----------|-------|
| Part | `RM_IHPSG13_1P_256x16_c2_bm_bist` |
| Process | IHP SG13CMOS5L (130 nm) |
| Organisation | 256 words × 16 bits |
| Ports | Single-port (shared read/write) |
| Total capacity per macro | 512 bytes (256 × 16-bit words) |
| Total capacity (10 macros) | 5120 bytes |
| Physical size | 236.80 µm × 118.78 µm each |

---

## 2. Black-Box Interface (`sram_bb.v`)

The black-box declaration is gated by `` `ifndef SIM `` — during simulation, a behavioural model is substituted.

| Port | Width | Direction | Description |
|------|-------|-----------|-------------|
| `A_CLK` | 1 | in | Clock |
| `A_MEN` | 1 | in | Memory enable (must be high for any access) |
| `A_WEN` | 1 | in | Write enable |
| `A_REN` | 1 | in | Read enable |
| `A_ADDR` | 8 | in | Address (0–255) |
| `A_DIN` | 16 | in | Write data |
| `A_DLY` | 1 | in | Delay mode (tied high — standard timing) |
| `A_DOUT` | 16 | out | Read data (available 1 cycle after `A_REN` + `A_MEN`) |
| `A_BM` | 16 | in | Bit mask (tied `0xFFFF` — all bits written) |
| `A_BIST_*` | — | in | Built-in self-test ports (all tied off — BIST unused) |

---

## 3. Per-Core Bus Arbitration

Each SRAM is shared between two masters: the **SPI slave** (for program loading) and the **CPU core** (for instruction fetch). The top-level `generate` block arbitrates with a simple priority scheme:

```text
  SPI write (sram_we[k]) ──┐
                            ├──► A_ADDR = sram_waddr (SPI) or pc_fetch (core)
  Core fetch (inst_ren)  ──┘    A_WEN  = sram_we[k]
                                A_REN  = !sram_we[k] && inst_ren
                                A_MEN  = sram_we[k] || inst_ren
```

**SPI write takes priority** — when `sram_we[k]` is asserted, the SRAM address bus is driven by `sram_waddr` and the core's fetch is blocked. This is safe because SPI loading happens during the initial programming phase before core execution begins (`run` is low).

### Bus signals per core `k`

| Signal | Source | Description |
|--------|--------|-------------|
| `sram_men_bus[k]` | `sram_wr \|\| inst_ren` | Memory enable |
| `sram_wr_bus[k]` | `sram_we[k]` | Write enable (from SPI) |
| `sram_ren_bus[k]` | `~sram_wr && inst_ren` | Read enable (from core pipeline) |
| `sram_addr_bus[k]` | `sram_wr ? sram_waddr : pc_fetch` | Address mux |
| `sram_dout_bus[k]` | SRAM `A_DOUT` | 16-bit instruction word → `inst_word` |

---

## 4. Instruction Fetch Timing

The SRAM is synchronous — `A_DOUT` is valid **one clock cycle** after the address is presented with `A_REN` high. This aligns naturally with the 2-stage pipeline:

```text
  Cycle N:    IF presents pc_if on A_ADDR, asserts A_REN
  Cycle N+1:  SRAM delivers inst_word on A_DOUT → EX stage executes
```

Branch bubbles and stall skid buffers in `cpu_core.v` account for this 1-cycle read latency.

---

## 5. Physical Placement

The 10 SRAM macros are placed in two rows of 5 on the TinyTapeout tile:

| Row | Instances | Orientation | Y position |
|-----|-----------|-------------|------------|
| Bottom | `sram_0` .. `sram_4` | FS (MX — flipped south) | y = 3.78 µm |
| Top | `sram_5` .. `sram_9` | N (R0 — normal) | y = 574.56 µm |

X positions: 206.40, 521.28, 836.16, 1151.04, 1465.92 µm (uniform spacing).

Power is delivered via vertical Metal4 stripes extended through the macros by [`odb_stripes.py`](../odb_stripes.py), connecting to the SRAM's `VDD!`, `VDDARRAY!`, and `VSS!` power pins. See [`GDS_SPEC.md`](../GDS_SPEC.md) for full physical design details.

---

## 6. Flat Instantiation

The 10 SRAM instances are created using a preprocessor macro (`INST_SRAM`) rather than a `generate` loop, producing flat instance names (`sram_0` through `sram_9`) required by OpenLane's floorplanning and the `FP_MACRO_HORIZONTAL_HALO` / `ROUTING_OBSTRUCTIONS` configuration in [`src/config.json`](config.json).
