# DRT & LVS Failure Root Cause Analysis & Config Patch (`v2-sram-10core`)

## 1. Failure Summary (CI Run `46161641977` @ `8b790cb`)

| Metric | Observed Value |
|---|---|
| DRT final violations (`45-openroad-detailedrouting`) | **51** (`sram_1`: 3, `sram_2`: 17, `sram_6`: 2, `sram_7`: 29) |
| Netgen LVS (`65-netgen-lvs`) | **FAIL** — `26,457` devices match, `26,228` vs `26,232` nets (`4` nets shorted: `_07926_`, `_08043_`, `_10718_`, `_11922_`) |
| Magic Illegal Overlaps (`63-magic-spiceextraction`) | **186** (`41` `obsm3/metal3`, `1` `obsm3/via3`, `144` `obsm4/metal4`) |
| Antenna check (`47-openroad-checkantennas-1`) | `1` remaining violating net/pin |
| PDN connectivity (`21-openroad-generatepdn`) | `PSM-0069` pre-`ExtendPowerStripes` warnings (`ERROR_ON_PDN_VIOLATIONS = 0` per TT template) |

---

## 2. Exact Root Cause Chain

1. **SRAM LEF Pin & `OBS` Geometry (`RM_IHPSG13_1P_256x16_c2_bm_bist.lef`):**
   - Exact macro footprint: **$236.80\,\mu\text{m} \times 118.78\,\mu\text{m}$**.
   - All `106` signal pins are on **`Metal2` only** (`x_local = [3.290, 233.510]`, `y_local = [0.000, 0.260]`; flipped to the top edge in `FS` orientation on `sram_0..4`).
   - `Metal3` has a solid `OBS`, while `Metal4` has partial `OBS` (`46.6%` coverage) leaving vertical `VDD!`, `VDDARRAY!`, and `VSS!` power columns exposed.
2. **Unobstructed GRT & Trapped Top-Row Stdcells:**
   - [`src/config.json`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/config.json) originally had **`ROUTING_OBSTRUCTIONS` unset** and **`GRT_MACRO_EXTENSION = 0`**.
   - With `sram_5..9` placed at `y = 544.32` (`top = 663.10`) and default `FP_MACRO_VERTICAL_HALO = 10`, **`1,105` stdcells** were placed in `8` narrow rows (`y = 676.62..703.08`) above `sram_5..9`.
   - `GlobalRouting` (`40`) routed guides straight through the SRAM interiors, and `DetailedRouting` (`45`) shorted nets across `Metal3` (`sram_2`: `spi_inst.dec_core_onehot[4]`) and onto `sram_7`'s exposed `Metal4` `VDD!/VSS!` pins (`_07926_`, `_08043_`, `_10718_`, `_11922_`).

---

## 3. Applied Fix in `src/config.json`

[`src/config.json`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/config.json) has been updated with:
1. **Top Row Shifted Up (`sram_5..9`):** Moved `y` from `544.32` to **`574.56`** (aligned to the `3.78 um` IHP row grid, top edge `693.34`) with **`"FP_MACRO_VERTICAL_HALO": 14`**, eliminating all stdcell rows above `sram_5..9` (`706.86 - 693.34 = 13.52 < 14`).
2. **GCell Keepout:** Set **`"GRT_MACRO_EXTENSION": 1`**.
3. **Pin-Safe `"ROUTING_OBSTRUCTIONS"` (`30` rects across `sram_0..9`):**
   - **`Metal2`:** Blocked across each macro body except a **`1.0 um` inset clear band** past the `0.26 um` `Metal2` pin face (`[3.78, 121.30]` for `sram_0..4` `FS`; `[575.82, 693.34]` for `sram_5..9` `N`).
   - **`Metal3` & `Metal4`:** Blocked across the full `236.80 x 118.78 um` macro footprints (`ExtendPowerStripes` draws ODB `SPECIALNETS` stripes directly regardless of routing blockages, and `46-odb-removeroutingobstructions` cleans up blockages after `DRT`).
