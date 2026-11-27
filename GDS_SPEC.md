# GDS Physical Design & Silicon Implementation Specification
**Project:** PivotVLSI 6-Core Protocol Emulator (`tt_um_protocol_emulator`)  
**Target:** Jane Street ASIC Competition (IHP 130nm SG13CMOS5L via Tiny Tapeout)  
**Status:** Signed Off — 100% Timing Closed, 0 DRC, 0 LVS, Clean TT Precheck

---

## 1. Physical Dimensions & Tile Allocation
- **Process Technology:** IHP SG13CMOS5L (130 nm, 1P5M - 1 Poly, 5 Metal Layers)
- **Tiny Tapeout Tile Configuration:** **8x4 Tiles** (Maximum 32-tile slot permitted for competition)
- **Die Dimensions:** $1724.16\,\mu\text{m} \times 710.64\,\mu\text{m}$
- **Core Bounding Box / Area:** $1721.28\,\mu\text{m} \times 706.86\,\mu\text{m}$ ($1.208\,\text{mm}^2$ / $1,208,170\,\mu\text{m}^2$)
- **Total Die Area:** $1.225\,\text{mm}^2$ ($1,225,260\,\mu\text{m}^2$)
- **Synthesized Standard Cell Area:** $0.802\,\text{mm}^2$ ($802,264\,\mu\text{m}^2$)
- **Post-PnR Standard Cell Area:** **$1.043\,\text{mm}^2$** ($1,043,160\,\mu\text{m}^2$, including CTS & timing-repair buffers)
- **Post-PnR Core Utilization:** **86.34%** (with $165,014\,\mu\text{m}^2$ fill cells; 0 DRT routing violations)

---

## 2. Gate & Standard Cell Breakdown
- **Synthesized Cell Count:** **43,070 standard cells**
- **Post-PnR Active Stdcell Count:** **60,378 cells** (93,722 total instances including 33,344 fill cells)
- **Sequential Elements (DFFs):** **8,697 cells** (`sg13cmos5l_dfrbpq_1`)
  - Dedicated split instruction RAMs (6 cores $\times$ 128×4 op, 64×4 op1, 16×4 op2) & jump tables (6 cores $\times$ 16×17) = 6,624 DFFs
  - Accumulator, B-register, scratchpad general-purpose registers, shadow PCs
  - Dual 8-byte TX/RX FIFOs per core (12 FIFOs total), timers, and CRC32 accelerator
- **Multiplexers (`mux2_1` / `mux4_1`):** **7,827 cells** (7,807 `mux2_1` + 20 `mux4_1`)
- **Combinational Logic:** **26,546 synthesized cells** (`nand`, `nor`, `and`, `or`, `a21oi`, `a22oi`, `o21ai`, `tiehi`, etc.)
- **PnR Timing & Clock Cells:** **16,019 timing-repair buffers** (10,696 hold + 5,323 slew/cap), **1,116 clock tree cells** (828 buffers + 288 inverters), **173 antenna diodes**
- **Total Nets / Wires:** **43,054 nets** (43,089 wire bits)
- **Total Routed Wire Length:** **$2,417,968\,\mu\text{m}$ ($2.418\,\text{meters}$ of on-chip copper)**
- **Clock Tree Fanout:** 8,697 flip-flop clock pins driven by a balanced H-tree buffer network

---

## 3. Signoff Timing Performance
- **Clock Period Constraint:** **$20.0\,\text{ns}$** ($50.0\,\text{MHz}$)
- **Worst-Case Corner (`nom_slow_1p08V_125C`):**
  - **Worst Setup Slack (`timing__setup__ws`):** **$+1.180\,\text{ns}$ (MET ✅)**
  - **WNS / TNS (Setup):** **$0.00\,\text{ns}$ / $0.00\,\text{ns}$**
  - **Violating Endpoints:** **0**
- **Typical Corner (`nom_typ_1p20V_25C`):**
  - **Setup Slack (`timing__setup__ws`):** **$+8.247\,\text{ns}$ (MET ✅)**
- **Fast Corner (`nom_fast_1p32V_m40C`):**
  - **Setup Slack (`timing__setup__ws`):** **$+12.235\,\text{ns}$ (MET ✅)**
- **Hold Timing (All PVT Corners):**
  - **Worst Hold Slack (`timing__hold__ws`):** **$+0.108\,\text{ns}$** (`nom_fast_1p32V_m40C`), **$+0.290\,\text{ns}$** (`nom_typ`), **$+0.616\,\text{ns}$** (`nom_slow`) **(MET ✅)**
  - **Hold Violations:** **0**

---

## 4. Physical Verification & Manufacturability
- **KLayout SG13CMOS5L DRC:** **Passed (0 errors)**
- **KLayout Pin Label Overlapping Drawing:** **Passed**
- **KLayout Zero Area Check:** **Passed**
- **Antenna Check:** **Passed (0 antenna ratio violations)**
- **Detailed Routing Conflicts (DRT):** **0 violations**
- **Tiny Tapeout Precheck (10/10 checks):** **Passed**
- **GDSII Artifacts:** Complete GDSII, LEF, DEF, SDF, and OASIS views generated in `tt_submission`
