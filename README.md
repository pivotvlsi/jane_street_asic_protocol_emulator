# 6-Core Protocol Emulator ASIC

This project is an official entry for the **Jane Street Hardware Challenge / ASIC Protocol Emulator Competition**, designed and developed by the team at **[PivotVLSI](https://pivotvlsi.in/)**. 

## Project Overview

The **6-Core Protocol Emulator** is a novel, highly optimized hardware-software co-design targeted for the **IHP 130nm CMOS5L PDK (`ihp-sg13cmos5l`)** on Tiny Tapeout, running at a signed-off **50 MHz** system clock.

Instead of using fixed-function hardware macros (like a dedicated hardware UART, SPI, or I2C peripheral), this ASIC features **six custom-designed, 8-bit accumulator-based soft-cores** (`संसाधक_०` through `संसाधक_५`) running concurrently in parallel. The cores execute a split-stream 4-bit nibble instruction ISA, share access to an 8-bit bidirectional protocol bus (`uio[7:0]`), feature hardware-synchronized shared pipeline registers (`SHARED_0` .. `SHARED_5`), and include a dedicated Two-Wire Debug controller (`dvitantri_shodhana`) to halt and inspect execution state in real-time.

This "software-defined peripheral" approach provides immense flexibility, allowing the ASIC to act as a UART transceiver, SPI Master, I2C Controller, USB Low-Speed bit-banger, or 10BASE-T Ethernet transceiver, simply by dynamically loading assembly firmware into on-chip RAM over a high-speed SPI configuration bus.

## Key Features
*   **6-Core Architecture:** 6 independent 8-bit accumulator cores running in parallel at 50 MHz.
*   **Two-Wire Debug Controller (`dvitantri_shodhana`):** Hardware debug tap to run, halt, resume, and read all internal registers (ACC, B, FLAGS, PC0, PC1, PC2, PIN_DIR, PIN_OUT) across all 6 cores via synchronous serial frames (`ui_in[3]`, `ui_in[2]`, `uo_out[7]`).
*   **8-Bit Bidirectional Protocol Bus (`uio[7:0]`):** Clean direction-masked OR-multiplexed physical pin interface across all 6 cores, with `uio[3:0]` active for competition protocols and `uio[7:4]` reserved.
*   **Zero Dedicated Hardware Peripherals:** All protocols are 100% bit-banged in software firmware.
*   **Dynamic Instruction RAM:** Firmware routines are dynamically loaded and hot-swapped into on-chip RAM over SPI by the host MCU (RP2040).
*   **Multi-Core Pipelining & Collaboration:** Cores can snoop the same wire simultaneously (e.g., Core 0 sampling UART data while Core 1 handles deserialization and Core 3 evaluates Parity in real-time; or Core 0 and Core 1 driving zero-skew differential signals for Ethernet TX+ / TX-).
*   **Rich Protocol Support:**
    *   **UART:** Basic TX, Dynamic Baud, Streaming TX, Noise-Resilient Center-Sampling RX, Framing Error & Parity Checking (`8E1`).
    *   **SPI:** Mode 0 full-duplex bit-banging master.
    *   **I2C:** Master TX/RX, Slave TX/RX with hardware clock stretching support.
    *   **USB 1.1 Low-Speed (1.5 Mbps):** 3-core pipelined transmission with automated hardware bit-stuffing, NRZI encoding, and EOP generation.
    *   **10BASE-T Ethernet (10 Mbps):** 4-core zero-skew differential transmission and 2-core Manchester edge decoding.
*   **Hardware FIFOs & Global Interrupt:** 8-byte RX and TX FIFOs per core with real-time overrun detection mapped to the `STATUS_FLAGS` register (Bit 6) and a unified global host interrupt on `uo_out[1]`.

## Physical Design & Tapeout Metrics (IHP 130nm CMOS5L)

The physical layout was hardened and signed off via the automated LibreLane / OpenROAD physical design flow targeting the **IHP 130nm CMOS5L** process (`ihp-sg13cmos5l`). All DRC, LVS, antenna, and timing checks passed with **zero violations**.

| Metric Category | Parameter | Reported Value | Signoff Status |
| :--- | :--- | :--- | :--- |
| **Die & Floorplan** | Die Dimensions / Area | $1724.16\ \mu\text{m} \times 710.64\ \mu\text{m}$ ($1.225\ \text{mm}^2$) | **PASS** (8x4 Tile Size) |
| | Core Dimensions / Area | $1721.28\ \mu\text{m} \times 706.86\ \mu\text{m}$ ($1.208\ \text{mm}^2$) | **PASS** |
| | Post-PnR Stdcell Utilization | $86.34\%$ ($1.043\ \text{mm}^2$ post-PnR / $0.802\ \text{mm}^2$ synth) | **PASS** (Zero routing violations) |
| **Cell & Net Count** | Post-PnR Stdcells (Total w/ Fill) | 60,378 stdcells (93,722 total w/ fill) | **PASS** |
| | Sequential Elements (DFFs) | 8,697 cells (`sg13cmos5l_dfrbpq_1`) | **PASS** |
| | Multiplexers (`mux2_1` / `mux4_1`) | 7,827 cells | **PASS** |
| | Timing Repair / Clock Buffers | 16,019 repair buffers + 1,116 clock cells | **PASS** |
| | Total Nets / Wire Bits | 43,054 nets / 43,089 wire bits | **PASS** |
| **Clock & Timing** | Operating Clock Frequency | 50.0 MHz ($T_{\text{period}} = 20.0\ \text{ns}$) | **PASS** |
| | Worst Setup Slack (`timing__setup__ws`) | $+1.180\ \text{ns}$ (Corner: `nom_slow_1p08V_125C`) | **PASS** (Zero violations) |
| | Typical Setup Slack (`timing__setup__ws`) | $+8.247\ \text{ns}$ (Corner: `nom_typ_1p20V_25C`) | **PASS** (Zero violations) |
| | Fast Setup Slack (`timing__setup__ws`) | $+12.235\ \text{ns}$ (Corner: `nom_fast_1p32V_m40C`) | **PASS** (Zero violations) |
| | Worst Hold Slack (`timing__hold__ws`) | $+0.108\ \text{ns}$ (Corner: `nom_fast_1p32V_m40C`) | **PASS** (Zero violations) |
| | Total Negative Slack (TNS) | $0.00\ \text{ns}$ | **PASS** (Clean closure) |
| **Routing & Physical Verification** | Total Routed Wirelength | $2,417,968\ \mu\text{m}$ ($2.418\ \text{m}$) | **PASS** |
| | Detailed Routing DRC Errors | **0 errors** (TritonRoute) | **PASS** |
| | Magic Signoff DRC Errors | **0 errors** | **PASS** |
| | KLayout Signoff DRC Errors | **0 errors** (`drc_sg13cmos5l.xml`) | **PASS** |
| | Netgen LVS Device/Net Differences | **0 errors** (100% matched) | **PASS** |
| | Antenna Violations | **0 violations** | **PASS** |
| | Tiny Tapeout Precheck | **10/10 checks** | **PASS** |

## Documentation Navigation
To understand the architecture and how to run the verification suite, please refer to the following documentation:

1.  **[Master Feature Specification](features.md)**: Comprehensive capability matrix, protocol breakdown, and hardware subsystem details.
2.  **[Architecture Overview](arch.md)**: Details the CPU internals, memory maps, inter-core communication, and the shared bus infrastructure.
3.  **[ISA Specification](isa_spec.md)**: The complete instruction set for the custom split-stream CPU.
4.  **[Pin Mapping](pin_mapping.md)**: The physical pinout mapping for the Tiny Tapeout ASIC framework.
5.  **[Verification Guide](verif_readme.md)**: Instructions on how to compile the assembly firmware and run the automated testbenches.
6.  **[Formal Verification & Verification Architecture](formal_verification.md)**: Details the formal verification methodology (SymbiYosys, SVA), mathematical invariants (FIFO safety, Two-Wire Debugger isolation, GPIO contention), and regression matrix.
7.  **[Physical Design & Silicon Implementation Specification](GDS_SPEC.md)**: Physical tapeout parameters, 8x4 tile allocation, standard cell breakdown, and signoff metrics on IHP 130nm.
8.  **[Limitations & Constraints](limitations.md)**: An honest look at the architectural bottlenecks, software debugging complexities, and theoretical maximum throughput.

---
*Built with silicon passion by [PivotVLSI](https://pivotvlsi.in/)*
