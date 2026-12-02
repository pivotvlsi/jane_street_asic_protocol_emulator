# Dual-Core UART RX Architecture (`v2-sram-10core`)

To eliminate sampling jitter and decouple bit-time tracking from deserialization, UART RX uses a **2-Stage Software Pipeline** across two cores (for example **Core 0 (The Sampler)** and **Core 1 (The Processor)** on `uio[3:0]`, or **Core 6** and **Core 7** on `uio[7:4]`):

- Communication runs through **`SHARED_1` (`0xA`)** (or any free `SHARED_0..SHARED_3` slot).
- When the Sampler executes `STORE SHARED_1`, hardware asserts `shared_valid[1] <= 1'b1`.
- When the Processor executes `LOAD SHARED_1`, hardware stalls the Processor (`mem_stall_k`) until `shared_valid[1] == 1'b1`, then delivers `shared_reg[1]` and clears `shared_valid[1] <= 1'b0`.

---

## Stage 1: Sampler Core
1. **Start Bit Detection:** Polls `PIN_STATE` (`0x6`) for a start-bit falling edge.
2. **Half-Bit Synchronization & Sampling:** Loads `TIMER_L` (`0x7`) for half a bit period, executes `LOAD TIMER_L` (hardware stall until `timer_zero`), verifies the start bit, and pushes `0xFF` to `SHARED_1`.
3. **Bit Loop:** Uses `TIMER_L` for full-bit intervals, reads `PIN_STATE`, and writes raw samples into `SHARED_1`.

---

## Stage 2: Processor Core
1. **Hardware Stall (`LOAD SHARED_1`):** Automatically freezes on `mem_stall` until the next bit sample arrives, clearing `shared_valid[1]` atomically on read.
2. **Bit Extraction & Assembly:** Masks the RX pin, shifts the sampled bit into MSB/Carry, merges into scratchpad register `R2`, and decrements the 8-bit loop counter in `R3` using `LOADIB 1` + `SUB`.
3. **Host Handoff:** After 8 bits, pushes the assembled byte into `TX_FIFO` (`0x4`).

---

## v2 Pipeline Timing Analysis
In the **2-stage (`IF -> EX`) unified 16-bit SRAM pipeline** ([`src/cpu_core.v`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/src/cpu_core.v)):
- Every non-branching instruction (`LOAD`, `STORE`, `LOADIB`, `AND`, `SHL`, `SHR`, `ADD`, `SUB`) executes in **1 clock cycle** (branches take **2 cycles** due to the 1-cycle SRAM fetch bubble `flush_ex`).
- Because `LOAD` and `STORE` each take 1 cycle (rather than 3 cycles in legacy multicycle FSMs), the Processor loop finishes all masking, shifting, accumulation, and counter updates well within one UART bit interval at 50 MHz. All UART `.asm` files assemble cleanly with [`verif/dasha_kendra_pariksha.py`](file:///c:/Users/rnish/vscode/Pasupathi/pivotvlsi/jane_street_workshop/verif/dasha_kendra_pariksha.py).
