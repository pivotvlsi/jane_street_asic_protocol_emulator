# GDS Physical Design & Silicon Implementation Specification (`v2-sram-10core`)

**Project:** PivotVLSI 10-Core Pipelined SRAM Protocol Emulator (`tt_um_protocol_emulator`)  
**Target:** Jane Street ASIC Competition (IHP 130 nm SG13CMOS5L via Tiny Tapeout)  
**Floorplan Status:** ✅ GDS CI **PASSED** — run [`47972773408`](https://github.com/pivotvlsi/jane_street_asic_protocol_emulator/actions/runs/47972773408) (`857cc9b`, 2026-12-08). All precheck, DRC, LVS, and viewer jobs green.

---

## 1. Physical Dimensions & Macro Floorplan
- **Process Technology:** IHP SG13CMOS5L (`ihp-sg13cmos5l`, 130 nm)
- **Tiny Tapeout Tile Configuration:** **8x4 Tiles**
- **Die Dimensions / Area:** $1724.16\,\mu\text{m} \times 710.64\,\mu\text{m}$ ($1,225,260\,\mu\text{m}^2$ / $1.225\,\text{mm}^2$)
- **Core Area:** $1,208,170\,\mu\text{m}^2$
- **Hard Macros:** 10 × `RM_IHPSG13_1P_256x16_c2_bm_bist` ($236.80 \times 118.78\,\mu\text{m}$ each = $281,271\,\mu\text{m}^2$ total macro area)
  - **Bottom row (`FS`, $y = 3.78\,\mu\text{m}$):** `sram_0` .. `sram_4` (`x = 206.40, 521.28, 836.16, 1151.04, 1465.92`)
  - **Top row (`N`, $y = 574.56\,\mu\text{m}$):** `sram_5` .. `sram_9` (`x = 206.40, 521.28, 836.16, 1151.04, 1465.92`, `FP_MACRO_VERTICAL_HALO = 14`, leaving 0 stdcell rows above the top row)
  - **Routing Blockages:** `30` `ROUTING_OBSTRUCTIONS` rects (`Metal2` inset `1.0 um` clear of `Metal2` signal pin faces; `Metal3`/`Metal4` full macro body) + `GRT_MACRO_EXTENSION = 1`, `GRT_ANTENNA_REPAIR_ITERS = 5`, `GRT_ANTENNA_REPAIR_MARGIN = 15`
- **Target Density / Margins:** `PL_TARGET_DENSITY_PCT = 48` (timing-driven GP up to `0.5076`; `48.9%` floorplan effective utilization, `40.568%` global placement utilization), `GPL/DPL_CELL_PADDING = 1`, `GRT_ADJUSTMENT = 0.15`, `GRT_ALLOW_CONGESTION = 0`, `LEFT/RIGHT_MARGIN_MULT = 6`, `TOP/BOTTOM_MARGIN_MULT = 1`

---

## 2. Synthesis & PnR Metrics
*(Baseline measurements from run `46161641977`; latest passing run `47972773408`.)*
- **Synthesized Instance Count (`06-yosys-synthesis`):** `19,454` total (`10` SRAM macros + `19,444` stdcells, including `2,863` `sg13cmos5l_dfrbpq_1` flip-flops, `0` unmapped cells, `0` latches)
- **Synthesized Stdcell Area:** $306,794.33\,\mu\text{m}^2$ ($140,254.93\,\mu\text{m}^2$ / $45.72\%$ sequential; $166,539.39\,\mu\text{m}^2$ combinational)
- **Clock Tree Synthesis (`36-openroad-cts`):** 2 clock nets (`clk` -> 10 SRAMs, `clk_regs` -> 2,863 FFs), root buffer `sg13cmos5l_buf_16`, H-tree topology (`239` buffers inserted)
- **Baseline Routed Wirelength (`45-openroad-detailedrouting`):** $1,672,559\,\mu\text{m}$ (`Metal2`: $533,673\,\mu\text{m}$, `Metal3`: $940,533\,\mu\text{m}$, `Metal4`: $198,352\,\mu\text{m}$, `198,875` vias)
- **IR Drop:** IRDropReport disabled (`OpenROAD.IRDropReport: null`) — PSM cannot trace through hard SRAM macros on a single-layer Metal4 PDN (PSM-0043/PSM-0069). Baseline IR drop (run `46161641977`): Average $35.7\,\mu\text{V}$ / Worst $298\,\mu\text{V}$ (`VPWR`), Average $34.4\,\mu\text{V}$ / Worst $263\,\mu\text{V}$ (`VGND`)

### Density, Utilization & Global Routing Congestion (Run `47972773408`)
- **Core Area:** `1,208,172.672 um^2` (`[IFP-0102]`)
- **Floorplan Effective Utilization:** `48.9%` (`0.489`, `[IFP-0104]`)
- **Placement Density:** `PL_TARGET_DENSITY_PCT = 48` (timing-driven GP up to `0.5076`), resulting in `40.568%` global placement utilization (`[GPL-0019]`)
- **Global Routing (`GRT-0096`) Final Congestion:** `38.70%` overall routing resource usage (`225,767` demand / `583,400` resource), `0 / 0 / 0` (Max H / Max V / Total) overflow across all layers (`GRT_ALLOW_CONGESTION = 0`), `2,144,044 um` total wirelength (`[INFO GRT-0018]`), `29,938` routed nets (`[INFO GRT-0014]`):

| Layer | Resource | Demand | Usage (%) | Max H / Max V / Total Overflow |
| --- | ---: | ---: | ---: | --- |
| `Metal1` | `0` | `0` | `0.00%` | `0 / 0 / 0` |
| `Metal2` | `181,474` | `84,014` | `46.30%` | `0 / 0 / 0` |
| `Metal3` | `238,269` | `137,308` | `57.63%` | `0 / 0 / 0` |
| `Metal4` | `163,657` | `4,445` | `2.72%` | `0 / 0 / 0` |
| **Total** | **`583,400`** | **`225,767`** | **`38.70%`** | **`0 / 0 / 0`** |

---

## 3. Timing Closure & Physical Verification Status
- **Clock Period Constraint:** $20.0\,\text{ns}$ ($50.0\,\text{MHz}$)
- **Pre-PNR Setup Slack (`12-openroad-staprepnr`, `nom_slow_1p08V_125C`):** $+5.077\,\text{ns}$ (`MET`, `WNS = 0.0`)
- **Post-PNR Setup & Hold WNS (`56-openroad-stapostpnr`, fast/typ/slow):** `timing__setup__wns = 0`, `timing__hold__wns = 0` (`0` setup/hold violations)
- **Latest Run Status (run `47972773408` @ `857cc9b`):** ✅ All precheck, DRC, LVS, and viewer jobs **PASSED**. `0` DRT violations, `0` LVS errors, `30,111` nets matched clean.
- **PDN Configuration:** Single-layer vertical Metal4 stripes only (no horizontal straps). SRAM power connected via `ExtendPowerStripes` (vertical M4 stripe-to-pin overlap). `ERROR_ON_PDN_VIOLATIONS = 0`, `IRDropReport` disabled.
- **Previous Failures & Fixes:**
  - Run `46161641977`: `51` DRT shorts + `4`-net LVS mismatch — fixed by adding `ROUTING_OBSTRUCTIONS` and moving `sram_5..9` to `y = 574.56`. See [`pd_fix.md`](pd_fix.md).
  - Run `47878916181`: `1`-net LVS mismatch (`30,112` vs `30,111`) — caused by horizontal M4 bus bars in `odb_stripes.py` shorting across signal routing in the SRAM channel. Fixed by removing bus bars (`857cc9b`).
