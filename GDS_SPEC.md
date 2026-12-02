# GDS Physical Design & Silicon Implementation Specification (`v2-sram-10core`)

**Project:** PivotVLSI 10-Core Pipelined SRAM Protocol Emulator (`tt_um_protocol_emulator`)  
**Target:** Jane Street ASIC Competition (IHP 130 nm SG13CMOS5L via Tiny Tapeout)  
**Floorplan Status:** Patched in [`src/config.json`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/config.json) (pin-safe SRAM `ROUTING_OBSTRUCTIONS` + `y = 574.56` top SRAM row) — awaiting GDS CI re-run after baseline run `46161641977`.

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
- **Target Density / Margins:** `PL_TARGET_DENSITY_PCT = 44`, `GPL/DPL_CELL_PADDING = 1`, `GRT_ADJUSTMENT = 0.15`, `GRT_ALLOW_CONGESTION = 0`, `LEFT/RIGHT_MARGIN_MULT = 6`, `TOP/BOTTOM_MARGIN_MULT = 1`

---

## 2. Synthesis & Baseline PnR Metrics (Baseline Run `46161641977`)
*(Measured from the pre-obstruction CI run artifacts in [`physical_design/runs/wokwi/`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/physical_design/runs/wokwi):)*
- **Synthesized Instance Count (`06-yosys-synthesis`):** `19,454` total (`10` SRAM macros + `19,444` stdcells, including `2,863` `sg13cmos5l_dfrbpq_1` flip-flops, `0` unmapped cells, `0` latches)
- **Synthesized Stdcell Area:** $306,794.33\,\mu\text{m}^2$ ($140,254.93\,\mu\text{m}^2$ / $45.72\%$ sequential; $166,539.39\,\mu\text{m}^2$ combinational)
- **Clock Tree Synthesis (`36-openroad-cts`):** 2 clock nets (`clk` -> 10 SRAMs, `clk_regs` -> 2,863 FFs), root buffer `sg13cmos5l_buf_16`, H-tree topology (`239` buffers inserted)
- **Baseline Routed Wirelength (`45-openroad-detailedrouting`):** $1,672,559\,\mu\text{m}$ (`Metal2`: $533,673\,\mu\text{m}$, `Metal3`: $940,533\,\mu\text{m}$, `Metal4`: $198,352\,\mu\text{m}$, `198,875` vias)
- **IR Drop (`57-openroad-irdropreport`):** Average $35.7\,\mu\text{V}$ / Worst $298\,\mu\text{V}$ (`VPWR`), Average $34.4\,\mu\text{V}$ / Worst $263\,\mu\text{V}$ (`VGND`)

---

## 3. Timing Closure & Physical Verification Status
- **Clock Period Constraint:** $20.0\,\text{ns}$ ($50.0\,\text{MHz}$)
- **Pre-PNR Setup Slack (`12-openroad-staprepnr`, `nom_slow_1p08V_125C`):** $+5.077\,\text{ns}$ (`MET`, `WNS = 0.0`)
- **Post-PNR Setup & Hold WNS (`56-openroad-stapostpnr`, fast/typ/slow):** `timing__setup__wns = 0`, `timing__hold__wns = 0` (`0` setup/hold violations)
- **Baseline Failure Fixed by Config Patch:** Run `46161641977` had `51` DRT shorts (`sram_1/2/6/7`), `1` antenna violation, and a `4`-net LVS mismatch (`26,228` vs `26,232` nets) due to missing `ROUTING_OBSTRUCTIONS` and top-row stdcells above `sram_5..9`. See [`pd_fix.md`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/pd_fix.md) for full geometry details.
