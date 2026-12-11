# PDN Stripe Extension Methodology (`v2-sram-10core`)

Custom power delivery network approach for the 10-core protocol emulator on the IHP SG13CMOS5L 130 nm process via Tiny Tapeout.

---

## 1. Why a custom PDN

The Tiny Tapeout CMOS5L tile has a **single-layer PDN**: vertical Metal4 stripes only, no horizontal straps. This creates a fundamental problem for hard macros:

- `pdngen` (OpenROAD's PDN generator) **trims its stripes around macros** — it cannot draw through them.
- The IHP SRAM (`RM_IHPSG13_1P_256x16_c2_bm_bist`) has its power pins (`VDD!`, `VDDARRAY!`, `VSS!`) on **Metal4 columns** — the same layer as the tile stripes.
- A per-macro grid in `pdngen` would need shapes on Metal4, but OpenROAD fails with `PDN-0232`/`PDN-0233` because the grid has nothing to connect: same-layer macro grid is a no-op.

The solution is **`Project.ExtendPowerStripes`**, a custom LibreLane step that runs immediately after `OpenROAD.GeneratePDN` and draws SRAM power stripes directly using the ODB API.

---

## 2. Flow integration

The step is registered by [`librelane_plugin_sram_pdn.py`](librelane_plugin_sram_pdn.py), which LibreLane auto-discovers (any `librelane_plugin_*.py` in the repo root). In [`src/config.json`](src/config.json):

```json
"substituting_steps": {
  "+Odb.ApplyDEFTemplate": "Project.ExtendPowerStripes",
  "OpenROAD.IRDropReport": null
}
```

> **IR-Drop Note:** `OpenROAD.IRDropReport` is disabled (`null`) because OpenROAD PSM cannot trace power through hard SRAM macros on a single-layer Metal4 PDN (`PSM-0043`/`PSM-0069`). Baseline pre-obstruction IR-drop measurements (run `46161641977`) were **298 µV** worst-case `VPWR` (35.7 µV avg) and **263 µV** worst-case `VGND` (34.4 µV avg).

This inserts `ExtendPowerStripes` right after `GeneratePDN` in the flow, before global routing.

---

## 3. How ExtendPowerStripes works

The core logic lives in [`odb_stripes.py`](odb_stripes.py) → `extend()`. It operates in several phases:

### Phase 1 — Column detection

For each SRAM instance, the script reads every `VDD!`, `VDDARRAY!`, and `VSS!` pin geometry on the SRAM's metal layer and builds a map of power column x-positions. It classifies each column into one of three SRAM regions:

- **Array L / Array R** — the two bit-cell arrays (many narrow power columns)
- **Band** — the standard-cell strip between the arrays (fewer, wider columns)

### Phase 2 — Stripe allocation (`allocate_sram`)

Each tile grid stripe that crosses the SRAM footprint is **moved onto the nearest free SRAM power column** of matching polarity. Then:

1. **Pair completion** — unpaired stripes get a partner (VPWR next to VGND or vice versa) in their region
2. **Band minimum** — the band gets at least 2 VPWR/VGND pairs, spread apart
3. **Every-other-column mode** (`--sram-array-every-other`) — in each bit-cell array, a VPWR/VGND pair on every other available pair position (5.62 µm column pitch), phased to keep existing grid pairs. This halves the stripe density vs `--sram-all-columns` while still feeding every region

### Phase 3 — Stripe drawing

For each allocated column, a **full-height Metal4 stripe** is drawn from core bottom to core top as an ODB `SPECIALNETS` wire (`dbSBox_create` with `"STRIPE"` type). The stripe runs straight through the SRAM, landing exactly on its power pin columns.

### Phase 4 — Tidying (`tidy`)

The abstract LEF exports every Metal4 power box as a PORT rect. Tiny Tapeout's pin check rejects any power port that doesn't span the full core height. So `tidy()`:

- Merges partial-height segments (pdngen's inter-macro gaps) into one full-height stripe per x
- Adds rail vias (Metal1→Metal4 stacks) on newly covered standard-cell rows
- Drops duplicate full-height copies drawn once per macro

---

## 4. SRAM power pin mapping

The IHP SRAM has three power pins not in the tile's netlist. [`src/config.json`](src/config.json) maps them via `set_global_connections`:

```json
"PDN_MACRO_CONNECTIONS": [
  "^sram_[0-9]+$ VPWR VGND VDD! VSS!",
  "^sram_[0-9]+$ VPWR VGND VDDARRAY! VSS!"
]
```

This tells OpenROAD: for any instance matching `sram_*`, connect `VDD!` and `VDDARRAY!` ITerms to `VPWR`, and `VSS!` to `VGND`. The connection is **logical** (the ITerm is assigned to the net); the **physical** connection comes from the Metal4 stripes overlapping the pin geometry.

---

## 5. Via stacking

When the SRAM's power columns are on a different metal layer than the tile stripes (e.g. Metal4 columns under TopMetal1 stripes), `extend()` creates via stacks from the stripe layer down to the SRAM layer. Via masters are selected from the design's existing via definitions, one per layer pair. Stacks are placed along each SRAM column at regular intervals (`--stack-pitch`, default 10 µm), avoiding a `--pin-face-margin` (default 3 µm) buffer around macro edges that carry signal pins — landing patches there would block pin escape routes.

In the current configuration (both tile stripes and SRAM columns on Metal4), via stacking is not needed — the stripe overlaps the pin directly.

---

## 6. Why IRDropReport is disabled

OpenROAD's IR drop analysis uses **PSM (Power Supply Model)**, which traces connectivity **geometrically** — it walks metal shapes on the layout. PSM cannot trace through a hard macro's internal power mesh (it's a black box). On a single-layer Metal4 PDN:

- `PSM-0043`: reports stripe geometry overlapping SRAM pins as "shorts" rather than connections
- `PSM-0039`: reports SRAM instances as unconnected (the logical ITerm connection is invisible to PSM)
- `PSM-0069`: fatal connectivity check failure

Since PSM fundamentally cannot handle this PDN topology, `IRDropReport` is disabled: `"OpenROAD.IRDropReport": null`. Baseline IR drop from an earlier run (`46161641977`) measured worst-case 298 µV on VPWR — well within margins at 1.8 V supply.

---

## 7. The bus bar incident

Commit `a9854c1` added horizontal Metal4 bus bars at each SRAM's channel-facing edge, spanning the full SRAM width (~200 µm), to bridge unstriped power columns for PSM. This caused a **1-net LVS mismatch** (CI run `47878916181`): the bus bars crossed signal routing in the channel on the same Metal4 layer, creating shorts that the layout extractor saw as an extra net (30,112 vs 30,111).

**Fix** (commit `857cc9b`): removed the bus bars entirely. The vertical stripes already provide the physical connection; the bus bars only aided PSM tracing, which is disabled. **Lesson**: on a single-layer PDN, any horizontal metal in the routing channel is dangerous — it shares the layer with signal wires.

---

## 8. Configuration knobs

| Variable | Default | Description |
|----------|---------|-------------|
| `EXTEND_STRIPES_LAYER` | `Metal4` | Tile's vertical PDN layer |
| `EXTEND_STRIPES_CLEARANCE` | `0.24 µm` | Spacing between drawn stripe and opposite-net rails/pins |
| `EXTEND_STRIPES_PIN_FACE_MARGIN` | `3 µm` | Via stack exclusion zone around macro signal-pin edges |
| `EXTEND_STRIPES_SRAM_ARRAY_EVERY_OTHER` | `true` | Half-density array stripe mode (every other pair position) |
| `EXTEND_STRIPES_MIN_PORT_WIDTH` | `2.1 µm` | Minimum stripe width for LEF port export (narrower stripes keep metal but no pin box) |
| `ERROR_ON_PDN_VIOLATIONS` | `0` | Suppress PDN connectivity errors (PSM cannot validate this topology) |
| `PDN_MACRO_CONNECTIONS` | see above | Logical SRAM pin → tile net mapping |
| `PDN_CFG` | `dir::pdn_cfg.tcl` | Custom PDN config omitting the per-macro grid |
