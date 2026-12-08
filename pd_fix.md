# Physical Design Failure Root Cause Analysis & Fixes (`v2-sram-10core`)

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

---

## 4. Bus Bar LVS Regression & Fix (CI Run `47878916181` → `47972773408`)

| Metric | Run `47878916181` (failed) | Run `47972773408` (fixed) |
|---|---|---|
| Netgen LVS | **FAIL** — `30,112` vs `30,111` nets (`1` extra net in layout) | ✅ **PASS** — `30,111` nets matched clean |
| Antenna check | `4` pin + `4` net violations | ✅ PASS |
| DRT violations | `0` | `0` |
| Precheck | skipped (LVS fail) | ✅ all 10 checks PASS |

**Root Cause:** Commit `a9854c1` added horizontal Metal4 bus bars in `odb_stripes.py` (lines 735-784) to bridge unstriped SRAM power columns for PSM connectivity analysis. Each bus bar spanned the full SRAM width (~200 µm) on Metal4 at the SRAM's channel-facing edge, extending into the routing channel where signal wires also run on Metal4. The layout extractor saw these as shorts between VPWR/VGND and signal nets, creating 1 extra net.

**Fix (commit `857cc9b`):** Removed the bus bar code entirely. The vertical Metal4 stripes already connect SRAM VDD!/VSS!/VDDARRAY! pins through direct overlap — the bus bars only aided PSM tracing, and IRDropReport is disabled (`OpenROAD.IRDropReport: null`) since PSM cannot trace through hard SRAM macros on a single-layer M4 PDN (PSM-0043/PSM-0069).

---

## 5. Current Status

✅ **All CI green** as of run [`47972773408`](https://github.com/pivotvlsi/jane_street_asic_protocol_emulator/actions/runs/47972773408) (`857cc9b`, 2026-12-08). GDS, precheck, and viewer jobs all passed.
