#!/usr/bin/env python3
"""दश-केन्द्र-प्रोटोकॉल-सत्यापन-यन्त्रम् (10-Core v2 SRAM Verification Suite).

Includes:
  - v2 16-bit unified instruction assembler (Sanskrit Devanagari symbols)
  - CRC-16-IBM reference engine matching sarvatrika_chakriya_punaravritti.v
  - Standalone full-chip Icarus Verilog runner for:
      1. verif/tb_10core_simultaneous.v (All 10 CPUs simultaneous multi-protocol)
      2. verif/tb_upper_cores_edge_cases.v (Core 6-9 + uio[7:4] edge cases)
"""

from dataclasses import dataclass
import os
import subprocess
import sys
from typing import Dict, List, Tuple


आदेश_संकेत_सारणी: Dict[str, int] = {
    "ADD": 0x0, "SUB": 0x1, "AND": 0x2, "XOR": 0x3,
    "SHR": 0x4, "SHL": 0x5, "NOP": 0x6, "LOADIB": 0x7,
    "SET0": 0x8, "SET1": 0x9, "LOADI": 0xA, "LOAD": 0xB,
    "STORE": 0xC, "JMP": 0xD, "JMPNZ": 0xE, "JMPC": 0xF,
}

पञ्जिका_संकेत_सारणी: Dict[str, int] = {
    "ACC": 0x0, "B": 0x1, "R2": 0x2, "R3": 0x3,
    "TX_FIFO": 0x4, "RX_FIFO": 0x5, "PIN_STATE": 0x6,
    "TIMER_L": 0x7, "TIMER_H": 0x8, "FLAGS": 0x8,
    "SHARED_0": 0x9, "SHARED_1": 0xA, "SHARED_2": 0xB,
    "SHARED_3": 0xC, "CRC_DATA": 0xD, "CRC_CTRL": 0xE,
    "PIN_DIR": 0xF,
}


@dataclass
class संयोजित_कार्यक्रमः:
    नाम: str
    शब्दाः: List[Tuple[int, str]]


class द्वितीय_संस्करण_संयोजक:
    """16-bit v2 SRAM instruction assembler for Core 0..9."""

    def संयोजनम्(self, नाम: str, पङ्क्तयः: List[str]) -> संयोजित_कार्यक्रमः:
        लक्ष्याणि: Dict[str, int] = {}
        निदेशाः: List[str] = []
        for मूल_पङ्क्ति in पङ्क्तयः:
            शोधितम् = मूल_पङ्क्ति.split("//")[0].strip()
            if not शोधितम्:
                continue
            if शोधितम्.endswith(":"):
                लक्ष्याणि[शोधितम्[:-1]] = len(निदेशाः)
            else:
                निदेशाः.append(शोधितम्)

        शब्दाः: List[Tuple[int, str]] = []
        for निदेशः in निदेशाः:
            अंशाः = निदेशः.split()
            क्रिया = आदेश_संकेत_सारणी[अंशाः[0].upper()]
            if क्रिया <= 0x6:
                शब्दः = क्रिया << 12
            elif क्रिया in (0x7, 0xA):
                शब्दः = (क्रिया << 12) | (int(अंशाः[1], 0) & 0xFF)
            elif क्रिया in (0x8, 0x9):
                शब्दः = (क्रिया << 12) | ((int(अंशाः[1], 0) & 0x3) << 8)
            elif क्रिया in (0xB, 0xC):
                शब्दः = (क्रिया << 12) | (पञ्जिका_संकेत_सारणी[अंशाः[1].upper()] << 8)
            else:
                शब्दः = (क्रिया << 12) | (लक्ष्याणि[अंशाः[1]] & 0xFF)
            शब्दाः.append((शब्दः, निदेशः))
        return संयोजित_कार्यक्रमः(नाम=नाम, शब्दाः=शब्दाः)


def सार्वत्रिक_चक्रिय_गणक(दत्त_अष्टकम्: int, विस्तृतम्: int = 16, बहुपदम्: int = 0x8005, बीजम्: int = 0xFFFF) -> Tuple[int, int]:
    """Reference CRC-16-IBM matching hardware sarvatrika_chakriya_punaravritti."""
    प्रतिबिम्ब_निवेशः = int(f"{दत्त_अष्टकम् & 0xFF:08b}"[::-1], 2)
    स्थितिः = बीजम् & ((1 << विस्तृतम्) - 1)
    मुखौटा = (1 << विस्तृतम्) - 1
    शीर्ष_अंकः = विस्तृतम् - 1
    for अंकः in range(8):
        निवेश_अंकः = (प्रतिबिम्ब_निवेशः >> (7 - अंकः)) & 1
        प्रथम_अंकः = (स्थितिः >> शीर्ष_अंकः) & 1
        स्थितिः = (स्थितिः << 1) & मुखौटा
        if प्रथम_अंकः ^ निवेश_अंकः:
            स्थितिः ^= (बहुपदम् & मुखौटा)
    प्रतिबिम्ब_निर्गमः = int(f"{स्थितिः:0{विस्तृतम्}b}"[::-1], 2)
    return (प्रतिबिम्ब_निर्गमः & 0xFF), ((प्रतिबिम्ब_निर्गमः >> 8) & 0xFF)


def दश_केन्द्र_कार्यक्रमाः() -> Dict[str, संयोजित_कार्यक्रमः]:
    """Builds verified programs for all 10 CPUs (Core 0..9)."""
    संयोजकः = द्वितीय_संस्करण_संयोजक()
    स्रोत_सारणी: Dict[str, List[str]] = {
        "core0_spi_master": [
            "SET1 0", "SET0 1", "SET0 2", "LOADI 0x07", "STORE PIN_DIR",
            "wait_tx:",
            "LOAD RX_FIFO", "STORE R2", "LOADI 8", "STORE R3",
            "SET0 0", "LOADI 4", "STORE TIMER_L", "LOAD TIMER_L",
            "bit_loop:",
            "LOAD R2", "SHL", "STORE R2", "JMPC mosi_1",
            "SET0 2", "JMP clk_lo_wait",
            "mosi_1:", "SET1 2",
            "clk_lo_wait:",
            "LOADI 4", "STORE TIMER_L", "LOAD TIMER_L",
            "SET1 1",
            "LOAD PIN_STATE", "LOADIB 0x08", "AND", "JMPNZ miso_1",
            "JMP clk_hi_wait",
            "miso_1:",
            "LOAD R2", "LOADIB 0x01", "ADD", "STORE R2",
            "clk_hi_wait:",
            "LOADI 4", "STORE TIMER_L", "LOAD TIMER_L",
            "SET0 1",
            "LOAD R3", "LOADIB 1", "SUB", "STORE R3", "JMPNZ bit_loop",
            "SET1 0", "SET0 2",
            "LOAD R2", "STORE TX_FIFO", "STORE SHARED_0",
            "JMP wait_tx",
        ],
        "core1_pipe": [
            "loop:", "LOAD SHARED_0", "LOADIB 0x11", "ADD", "STORE SHARED_1", "JMP loop",
        ],
        "core2_pipe": [
            "loop:", "LOAD SHARED_1", "LOADIB 0x55", "XOR", "STORE SHARED_2", "JMP loop",
        ],
        "core3_pipe": [
            "loop:", "LOAD SHARED_2", "STORE R2", "LOADI 5", "STORE TIMER_L",
            "LOAD TIMER_L", "LOAD R2", "LOADIB 0x22", "ADD", "STORE SHARED_3", "JMP loop",
        ],
        "core4_pipe": [
            "loop:", "LOAD SHARED_3", "LOADIB 0x0F", "XOR", "STORE TX_FIFO", "JMP loop",
        ],
        "core5_coproc": [
            "loop:", "LOAD RX_FIFO", "LOADIB 0xA5", "XOR", "STORE R2",
            "LOADI 8", "STORE TIMER_L", "LOAD TIMER_L", "LOAD R2",
            "LOADIB 0x0D", "ADD", "STORE TX_FIFO", "JMP loop",
        ],
        "core6_uart_tx": [
            "SET1 0", "LOADI 0x01", "STORE PIN_DIR",
            "wait_byte:",
            "LOAD RX_FIFO", "STORE R2", "LOADI 8", "STORE R3",
            "SET0 0", "LOADI 23", "STORE TIMER_L", "LOAD TIMER_L",
            "tx_bit:",
            "LOAD R2", "SHR", "STORE R2", "JMPC bit_hi",
            "SET0 0", "JMP bit_hold",
            "bit_hi:", "SET1 0",
            "bit_hold:",
            "LOADI 18", "STORE TIMER_L", "LOAD TIMER_L",
            "LOAD R3", "LOADIB 1", "SUB", "STORE R3", "JMPNZ tx_bit",
            "SET1 0", "LOADI 24", "STORE TIMER_L", "LOAD TIMER_L",
            "JMP wait_byte",
        ],
        "core7_manch_tx": [
            "LOADI 0x02", "STORE PIN_DIR",
            "idle:", "SET0 1", "LOAD RX_FIFO", "STORE R2", "LOADI 8", "STORE R3",
            "mloop:",
            "LOAD R2", "SHL", "STORE R2", "JMPC m_one",
            "SET0 1", "LOADI 19", "STORE TIMER_L", "LOAD TIMER_L", "SET1 1", "JMP m_tail",
            "m_one:",
            "SET1 1", "LOADI 19", "STORE TIMER_L", "LOAD TIMER_L", "SET0 1",
            "m_tail:",
            "LOADI 7", "STORE TIMER_L", "LOAD TIMER_L",
            "LOAD R3", "LOADIB 1", "SUB", "STORE R3", "JMPNZ mloop",
            "LOADI 0xAA", "STORE TX_FIFO", "JMP idle",
        ],
        "core8_uart_rx": [
            "LOADI 0x00", "STORE PIN_DIR",
            "poll_start:",
            "LOAD PIN_STATE", "LOADIB 0x04", "AND", "JMPNZ poll_start",
            "LOADI 35", "STORE TIMER_L", "LOAD TIMER_L",
            "LOADI 0x00", "STORE R2", "LOADI 8", "STORE R3",
            "rx_bit:",
            "LOAD R2", "SHR", "STORE R2",
            "LOAD PIN_STATE", "LOADIB 0x04", "AND", "JMPNZ rx_hi",
            "JMP rx_wait",
            "rx_hi:",
            "LOAD R2", "LOADIB 0x80", "ADD", "STORE R2",
            "rx_wait:",
            "LOADI 12", "STORE TIMER_L", "LOAD TIMER_L",
            "LOAD R3", "LOADIB 1", "SUB", "STORE R3", "JMPNZ rx_bit",
            "LOAD R2", "STORE TX_FIFO",
            "LOADI 20", "STORE TIMER_L", "LOAD TIMER_L",
            "JMP poll_start",
        ],
        "core9_od_crc": [
            "SET0 3",
            "loop:",
            "LOAD RX_FIFO", "STORE R2",
            "LOADI 0x08", "STORE PIN_DIR",
            "LOADI 12", "STORE TIMER_L", "LOAD TIMER_L",
            "LOADI 0x00", "STORE PIN_DIR",
            "LOAD R2", "STORE CRC_DATA",
            "LOADI 0x00", "STORE CRC_CTRL", "NOP",
            "LOAD CRC_DATA", "STORE TX_FIFO",
            "LOADI 0x05", "STORE CRC_CTRL",
            "LOAD R2", "STORE CRC_DATA", "NOP", "NOP", "NOP",
            "LOAD CRC_DATA", "STORE TX_FIFO",
            "LOADI 0x04", "STORE CRC_CTRL",
            "JMP loop",
        ],
    }
    return {नाम: संयोजकः.संयोजनम्(नाम, पङ्क्तयः) for नाम, पङ्क्तयः in स्रोत_सारणी.items()}


def वेरीलॉग_परीक्षण_चालनम्(नाम: str, परीक्षण_सञ्चिका: str, अपेक्षित_पताका: str) -> bool:
    """Compiles and simulates a full-chip tt_um_protocol_emulator testbench."""
    निर्गम_सञ्चिका = f"verif_output/{os.path.splitext(os.path.basename(परीक्षण_सञ्चिका))[0]}.vvp"
    os.makedirs("verif_output", exist_ok=True)
    संकलन_आदेशः = [
        "iverilog", "-g2012", "-DSIM", "-o", निर्गम_सञ्चिका,
        "verif/RM_IHPSG13_1P_256x16_c2_bm_bist_sim.v",
        "src/decoder.v", "src/cpu_core.v", "src/timer.v", "src/fifo.v",
        "src/sarvatrika_chakriya_punaravritti.v", "src/spi_slave.v",
        "src/dvitantri_shodhana.v", "src/tt_um_protocol_emulator.v",
        परीक्षण_सञ्चिका,
    ]
    संकलन_फलम् = subprocess.run(संकलन_आदेशः, capture_output=True, text=True)
    if संकलन_फलम्.returncode != 0:
        print(f"  [FAIL] {नाम}: Compile error:\n{संकलन_फलम्.stderr}")
        return False

    # Icarus Verilog 12 vvp leaves TD_<scope>.<task> labels unquoted and rejects UTF-8 there.
    with open(निर्गम_सञ्चिका, "r", encoding="utf-8", errors="ignore") as सञ्चिका:
        वीवीपी_पाठः = सञ्चिका.read()
    प्रतीक_कोशः: Dict[str, str] = {}
    संशोधित_पङ्क्तयः: List[str] = []
    for पङ्क्तिः in वीवीपी_पाठः.splitlines(keepends=True):
        if "TD_" in पङ्क्तिः:
            अंशाः = पङ्क्तिः.split("TD_")
            नूतन_पङ्क्तिः = अंशाः[0]
            for खण्डः in अंशाः[1:]:
                सीमा = len(खण्डः)
                for idx, ch in enumerate(खण्डः):
                    if ch in (" ", "\t", ",", ";", "\r", "\n"):
                        सीमा = idx
                        break
                नाम_मूल = "TD_" + खण्डः[:सीमा]
                if any(ord(c) > 127 for c in नाम_मूल):
                    if नाम_मूल not in प्रतीक_कोशः:
                        प्रतीक_कोशः[नाम_मूल] = f"TD_sanskrit_{len(प्रतीक_कोशः)}"
                    नूतन_पङ्क्तिः += प्रतीक_कोशः[नाम_मूल] + खण्डः[सीमा:]
                else:
                    नूतन_पङ्क्तिः += नाम_मूल + खण्डः[सीमा:]
            संशोधित_पङ्क्तयः.append(नूतन_पङ्क्तिः)
        else:
            संशोधित_पङ्क्तयः.append(पङ्क्तिः)
    with open(निर्गम_सञ्चिका, "w", encoding="utf-8") as सञ्चिका:
        सञ्चिका.write("".join(संशोधित_पङ्क्तयः))

    अनुकरण_फलम् = subprocess.run(["vvp", निर्गम_सञ्चिका], capture_output=True, text=True)
    if अनुकरण_फलम्.returncode != 0 or "FAILED" in अनुकरण_फलम्.stdout or अपेक्षित_पताका not in अनुकरण_फलम्.stdout:
        print(f"  [FAIL] {नाम}: Simulation failed:\n{अनुकरण_फलम्.stdout}\n{अनुकरण_फलम्.stderr}")
        return False

    print(f"  [PASS] {नाम} -> {अपेक्षित_पताका}")
    return True


def मुख्य_कार्यम्() -> None:
    संयोजिताः = दश_केन्द्र_कार्यक्रमाः()
    if "--dump-hex" in sys.argv:
        for नाम, कार्यम् in संयोजिताः.items():
            शब्द_पङ्क्ति = ", ".join(f"16'h{शब्द:04X}" for शब्द, _ in कार्यम्.शब्दाः)
            print(f"// {नाम} ({len(कार्यम्.शब्दाः)} words)\n{शब्द_पङ्क्ति}\n")
        लो_३१, उच्च_३१ = सार्वत्रिक_चक्रिय_गणक(0x31)
        लो_ए५, उच्च_ए५ = सार्वत्रिक_चक्रिय_गणक(0xA5)
        print(f"// CRC16-IBM(0x31) = lo:0x{लो_३१:02X}, hi:0x{उच्च_३१:02X}")
        print(f"// CRC16-IBM(0xA5) = lo:0x{लो_ए५:02X}, hi:0x{उच्च_ए५:02X}")
        return

    परीक्षण_सूची = [
        ("10-Core Simultaneous Multi-Protocol (Core 0..9 + uio[3:0] & uio[7:4])",
         "verif/tb_10core_simultaneous.v", "10CORE_SIMULTANEOUS_PASS"),
        ("Upper 4 CPUs Edge Cases (Core 6..9 SPI/FIFO/Pin/Dbg/Shared/Overrun)",
         "verif/tb_upper_cores_edge_cases.v", "UPPER_4_CORES_EDGE_CASES_PASS"),
    ]
    सफल_संख्या = 0
    for नाम, सञ्चिका, पताका in परीक्षण_सूची:
        if os.path.exists(सञ्चिका):
            if वेरीलॉग_परीक्षण_चालनम्(नाम, सञ्चिका, पताका):
                सफल_संख्या += 1
        else:
            print(f"  [FAIL] Missing testbench: {सञ्चिका}")
            sys.exit(1)

    if सफल_संख्या != len(परीक्षण_सूची):
        sys.exit(1)
    print(f"FULL-CHIP 10-CORE VERIFICATION PASSED: {सफल_संख्या}/{len(परीक्षण_सूची)} suites.")


if __name__ == "__main__":
    मुख्य_कार्यम्()
