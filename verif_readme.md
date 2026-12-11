# Verification Suite Guide (`v2-sram-10core`)

The v2 verification suite validates the **10-Core Pipelined SRAM Protocol Emulator** ([`src/tt_um_protocol_emulator.v`](src/tt_um_protocol_emulator.v)) using Icarus Verilog, a cycle-accurate Python golden model, mutation fault injection, and SymbiYosys formal verification.

---

## Prerequisites
* **Python 3**
* **Icarus Verilog (`iverilog` & `vvp`)**
* **SymbiYosys (`sby`) / pytest** *(optional, for `formal/`)*

---

## 1. Master Regression & 10-Core Full-Chip Suite

Run the complete local & CI gate:
```bash
python regress/run_regression.py
```

Or invoke the 10-core testbench orchestrator directly:
```bash
python verif/dasha_kendra_pariksha.py
```

This builds v2 16-bit machine code using `द्वितीय_संस्करण_संयोजक` and runs **10 suites** (9 full-chip testbenches against [`verif/RM_IHPSG13_1P_256x16_c2_bm_bist_sim.v`](verif/RM_IHPSG13_1P_256x16_c2_bm_bist_sim.v) plus [`formal/tb_formal_assertions.v`](formal/tb_formal_assertions.v)):
1. **[`verif/tb_10core_simultaneous.v`](verif/tb_10core_simultaneous.v):** Exercises all 10 cores simultaneously across both pin domains (`uio[3:0]` and `uio[7:4]`), including SPI Master (`Core 0`), 4-stage MIMD `SHARED_0..3` pipeline (`Cores 1..4`), Timer + ALU co-processor (`Core 5`, `(input ^ 0xA5) + 0x0D`), UART TX (`Core 6`), Manchester TX (`Core 7`), async UART RX (`Core 8`), Open-Drain + Universal CRC-16-IBM (`Core 9`), and two-wire debug halt/resume/register inspection.
2. **[`verif/tb_upper_cores_edge_cases.v`](verif/tb_upper_cores_edge_cases.v):** Validates Core `6..9` FIFO isolation, invalid SPI core ID rejection (`0x0A..0x0F`, `0x1A..0x1F`, `0x2A..0x2F`), `uio[3:0]`/`uio[7:4]` bus isolation, `Core 9 > ... > Core 0` shared-register priority, TX FIFO overrun latching/clearing (`FLAGS[6]`), and dynamic SPI CRC-16-CCITT preload.
3. **[`verif/tb_isa_crc_timer_i2c_cases.v`](verif/tb_isa_crc_timer_i2c_cases.v):** Validates ALU flags/branches, 16-bit timer (`>255` cycles), I2C Master + ACK, full debug reg/PC readback, barrier-synced same-cycle priority, and CRC-8/16 XOR-out & reflection.
4. **[`verif/tb_can_swd_jtag_simultaneous.v`](verif/tb_can_swd_jtag_simultaneous.v):** Validates simultaneous CAN 2.0A TX/RX with 5-bit stuffing, ARM SWD Master + Target BFM, and JTAG TAP Master + Target FSM.
5. **[`verif/tb_spi_modes_i2c_slave_simultaneous.v`](verif/tb_spi_modes_i2c_slave_simultaneous.v):** Validates SPI Master Modes 1/2/3 alongside I2C Slave Receiver + ACK across both pin domains.
6. **[`verif/tb_onewire_ps2_midi_simultaneous.v`](verif/tb_onewire_ps2_midi_simultaneous.v):** Validates Dallas 1-Wire Master, PS/2 Device TX, and MIDI TX concurrently.
7. **[`verif/tb_ws2812_servo_ir_simultaneous.v`](verif/tb_ws2812_servo_ir_simultaneous.v):** Validates WS2812 NeoPixel TX, Servo PWM, and NEC IR TX concurrently.
8. **[`verif/tb_lin_hdlc_dshot_simultaneous.v`](verif/tb_lin_hdlc_dshot_simultaneous.v):** Validates LIN Bus Commander TX, HDLC Frame TX, and DShot300 ESC TX concurrently.
9. **[`verif/tb_usb_ls_crc_simultaneous.v`](verif/tb_usb_ls_crc_simultaneous.v):** Validates USB 1.1 Low-Speed NRZI TX/RX loopback with concurrent CRC-16 computation.
10. **[`formal/tb_formal_assertions.v`](formal/tb_formal_assertions.v):** Simulation-based FIFO `DEPTH=8` and direction-masked pin non-contention assertions (`सर्व-औपचारिक-प्रमाणानि सिद्धानि!`).

---

## 2. Differential Golden Model (`verif/golden_model.py`)

Compares `cpu_core.v` + `fifo.v` + `timer.v` (`verif/tb_diff_cosim.v`) cycle-by-cycle against the independent `GoldenCoreV2` Python model across random instruction streams (`ADD`, `SUB`, `AND`, `XOR`, `SHR`, `SHL`, `NOP`, `LOADIB`, `SET0/1`, `LOADI`, `LOAD`, `STORE`, `JMP`, `JMPNZ`, `JMPC`) including branch flush bubbles and FIFO stall skid buffering:

```bash
python verif/golden_model.py --seeds 20
```

---

## 3. Mutation / Broken-Design Campaign (`verif/run_mutations.py`)

Injects 10 realistic RTL faults into temporary copies of [`src/fifo.v`](src/fifo.v) and [`src/cpu_core.v`](src/cpu_core.v) and confirms every mutant is caught (`10/10 killed`):

```bash
python verif/run_mutations.py
```

---

## 4. Cocotb Protocol Verification (`test/test_cocotb_protocols.py`)

Runs 5 Cocotb protocol tests against [`src/tt_um_protocol_emulator.v`](src/tt_um_protocol_emulator.v) (`RX_FIFO` -> `SHARED_0` -> `TX_FIFO` pipeline, `uio[3:0]` <-> `uio[7:4]` loopback, SPI-configured CRC-16/IBM on Core 9, JTAG Test-Logic-Reset on Core 2, and Manchester TX on Core 7):

```bash
pytest test/test_cocotb_protocols.py
```

---

## 5. Formal Verification (`formal/`)

Defined across 5 SymbiYosys `.sby` targets ([`formal/protocol_emulator.sby`](formal/protocol_emulator.sby), [`formal/cpu_core.sby`](formal/cpu_core.sby), [`formal/decoder.sby`](formal/decoder.sby), [`formal/fifo.sby`](formal/fifo.sby), [`formal/timer.sby`](formal/timer.sby)) with harnesses `formal_*.sv`, plus [`formal/tb_formal_assertions.v`](formal/tb_formal_assertions.v) and [`formal/test_formal_cocotb.py`](formal/test_formal_cocotb.py):

```bash
cd formal
sby -f protocol_emulator.sby
sby -f cpu_core.sby
sby -f decoder.sby
sby -f fifo.sby
sby -f timer.sby
```
