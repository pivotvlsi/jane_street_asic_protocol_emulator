"""Cocotb verification suite for the 10-Core 2nd-Gen Universal Protocol Emulator."""

import os
import sys
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

_संयोजक_मार्ग = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "verif"))
if _संयोजक_मार्ग not in sys.path:
    sys.path.insert(0, _संयोजक_मार्ग)

from dasha_kendra_pariksha import द्वितीय_संस्करण_संयोजक, सार्वत्रिक_चक्रिय_गणक


async def घड़ी_आरम्भ(परीक्ष्यम्):
    """Starts 50 MHz system clock, clears SRAM banks to NOP, and applies clean reset."""
    cocotb.start_soon(Clock(परीक्ष्यम्.clk, 20, unit="ns").start())
    परीक्ष्यम्.ena.value = 1
    परीक्ष्यम्.rst_n.value = 0
    परीक्ष्यम्.ui_in.value = 0x01  # ui_in[0] = spi_cs idle high
    परीक्ष्यम्.uio_in.value = 0
    for क in range(10):
        स्मृतिः = getattr(परीक्ष्यम्, f"sram_{क}").mem
        for प in range(64):
            स्मृतिः[प].value = 0x6000
    await Timer(100, unit="ns")
    परीक्ष्यम्.rst_n.value = 1
    await RisingEdge(परीक्ष्यम्.clk)


async def शोधक_सन्देश(परीक्ष्यम्, सन्देशः: int) -> int:
    """Executes a 16-bit Two-Wire Debug transaction (ui_in[3]=dbg_sclk, ui_in[2]=dbg_din, uo_out[7]=dbg_dout)."""
    प्रतिक्रिया = 0
    आधारम् = int(परीक्ष्यम्.ui_in.value) & 0xF3  # Clear bit 2 (din) and bit 3 (sclk)
    for ब in range(15, -1, -1):
        बिट = (सन्देशः >> ब) & 1
        परीक्ष्यम्.ui_in.value = आधारम् | (बिट << 2)
        await Timer(40, unit="ns")
        परीक्ष्यम्.ui_in.value = आधारम् | (बिट << 2) | 0x08  # dbg_sclk=1
        await Timer(40, unit="ns")
        परीक्ष्यम्.ui_in.value = आधारम् | (बिट << 2)         # dbg_sclk=0
        await Timer(20, unit="ns")
        निर्गमः = (int(परीक्ष्यम्.uo_out.value) >> 7) & 1
        प्रतिक्रिया = (प्रतिक्रिया << 1) | निर्गमः
    await Timer(60, unit="ns")
    return प्रतिक्रिया


async def सर्व_केन्द्र_विरामः(परीक्ष्यम्):
    """Halts all 10 CPU cores via Two-Wire Debug."""
    for क in range(10):
        await शोधक_सन्देश(परीक्ष्यम्, 0x4001 | (क << 10))


async def केन्द्र_संचालनम्(परीक्ष्यम्, केन्द्रः: int, विरामः: bool = False):
    """Resumes or halts a single CPU core via Two-Wire Debug."""
    आदेशः = (0x4001 if विरामः else 0x4000) | (केन्द्रः << 10)
    await शोधक_सन्देश(परीक्ष्यम्, आदेशः)


async def एस्_पी_आइ_अष्टक(परीक्ष्यम्, दत्तम्: int) -> int:
    """Shifts one byte over Mode-0 SPI (ui_in[0]=cs, ui_in[1]=sclk, ui_in[2]=mosi, uo_out[0]=miso)."""
    प्राप्तम् = 0
    for ब in range(7, -1, -1):
        मोसी = (दत्तम् >> ब) & 1
        परीक्ष्यम्.ui_in.value = 0x00 | (मोसी << 2)
        await Timer(40, unit="ns")
        परीक्ष्यम्.ui_in.value = 0x02 | (मोसी << 2)  # sclk=1
        await Timer(20, unit="ns")
        मीसो = int(परीक्ष्यम्.uo_out.value) & 1
        प्राप्तम् = (प्राप्तम् << 1) | मीसो
        await Timer(20, unit="ns")
        परीक्ष्यम्.ui_in.value = 0x00 | (मोसी << 2)  # sclk=0
    return प्राप्तम्


async def एस्_पी_आइ_द्वय_लेखनम्(परीक्ष्यम्, आदेशः: int, दत्तम्: int):
    """Writes command + byte over SPI."""
    परीक्ष्यम्.ui_in.value = 0x00
    await Timer(80, unit="ns")
    await एस्_पी_आइ_अष्टक(परीक्ष्यम्, आदेशः)
    await एस्_पी_आइ_अष्टक(परीक्ष्यम्, दत्तम्)
    परीक्ष्यम्.ui_in.value = 0x01
    await Timer(80, unit="ns")


async def एस्_पी_आइ_टीएक्स_पठनम्(परीक्ष्यम्, केन्द्रः: int) -> int:
    """Pops one byte from a core's TX FIFO using command 0x20|core."""
    परीक्ष्यम्.ui_in.value = 0x00
    await Timer(80, unit="ns")
    await एस्_पी_आइ_अष्टक(परीक्ष्यम्, 0x20 | केन्द्रः)
    मानम् = await एस्_पी_आइ_अष्टक(परीक्ष्यम्, 0x00)
    परीक्ष्यम्.ui_in.value = 0x01
    await Timer(80, unit="ns")
    return मानम्


async def एस्_राम_कार्यक्रम_लेखनम्(परीक्ष्यम्, केन्द्रः: int, पङ्क्तयः):
    """Assembles and uploads firmware into a core's SRAM via SPI command 0x00|core."""
    संयोजकः = द्वितीय_संस्करण_संयोजक()
    सङ्कलितम् = संयोजकः.संयोजनम्(f"core{केन्द्रः}", पङ्क्तयः)
    परीक्ष्यम्.ui_in.value = 0x00
    await Timer(80, unit="ns")
    await एस्_पी_आइ_अष्टक(परीक्ष्यम्, केन्द्रः & 0x0F)
    for शब्दः, _ in सङ्कलितम्.शब्दाः:
        await एस्_पी_आइ_अष्टक(परीक्ष्यम्, (शब्दः >> 8) & 0xFF)
        await एस्_पी_आइ_अष्टक(परीक्ष्यम्, शब्दः & 0xFF)
    # Pad two NOP words so sequential pre-fetch past final JMP never hits uninitialized X
    for _ in range(2):
        await एस्_पी_आइ_अष्टक(परीक्ष्यम्, 0x60)
        await एस्_पी_आइ_अष्टक(परीक्ष्यम्, 0x00)
    परीक्ष्यम्.ui_in.value = 0x01
    await Timer(80, unit="ns")


@cocotb.test()
async def test_युआर्ट_अन्तर्केन्द्र_संवादः(परीक्ष्यम्):
    """Tests RX_FIFO -> SHARED_0 -> TX_FIFO pipeline across Core 0 and Core 1 (10-core v2 RTL)."""
    await घड़ी_आरम्भ(परीक्ष्यम्)
    await सर्व_केन्द्र_विरामः(परीक्ष्यम्)

    await एस्_राम_कार्यक्रम_लेखनम्(परीक्ष्यम्, 0, [
        "LOAD RX_FIFO", "STORE SHARED_0", "spin:", "JMP spin",
    ])
    await एस्_राम_कार्यक्रम_लेखनम्(परीक्ष्यम्, 1, [
        "LOAD SHARED_0", "LOADIB 0x11", "ADD", "STORE TX_FIFO", "spin:", "JMP spin",
    ])

    await केन्द्र_संचालनम्(परीक्ष्यम्, 0, विरामः=False)
    await केन्द्र_संचालनम्(परीक्ष्यम्, 1, विरामः=False)

    # Push 0x42 to Core 0 RX_FIFO (cmd 0x10); also probe invalid ID 0x1F (ignored)
    await एस्_पी_आइ_द्वय_लेखनम्(परीक्ष्यम्, 0x10, 0x42)
    await एस्_पी_आइ_द्वय_लेखनम्(परीक्ष्यम्, 0x1F, 0xEE)

    for _ in range(30):
        await RisingEdge(परीक्ष्यम्.clk)
        if (int(परीक्ष्यम्.uo_out.value) >> 1) & 1:
            break

    assert ((int(परीक्ष्यम्.uo_out.value) >> 1) & 1) == 1, "global_irq did not assert for Core 1 TX FIFO"
    assert int(परीक्ष्यम्.core_gen[0].rx_f.empty.value) == 1, "Core 0 RX FIFO should be drained"
    assert int(परीक्ष्यम्.core_gen[1].tx_f.empty.value) == 0, "Core 1 TX FIFO should hold result"

    परिणामः = await एस्_पी_आइ_टीएक्स_पठनम्(परीक्ष्यम्, 1)
    assert परिणामः == 0x53, f"Expected 0x42 + 0x11 = 0x53, got 0x{परिणामः:02x}"


@cocotb.test()
async def test_द्विदिश_लूपबैकः(परीक्ष्यम्):
    """Tests uio[3:0] <-> uio[7:4] pin isolation & loopback between Core 0 and Core 6."""
    await घड़ी_आरम्भ(परीक्ष्यम्)
    await सर्व_केन्द्र_विरामः(परीक्ष्यम्)

    # Core 0 drives nibble 0x5 onto uio_out[3:0]
    await एस्_राम_कार्यक्रम_लेखनम्(परीक्ष्यम्, 0, [
        "SET1 0", "SET0 1", "SET1 2", "SET0 3",
        "LOADI 0x0F", "STORE PIN_DIR",
        "spin:", "JMP spin",
    ])
    # Core 6 waits slightly, reads uio_in[7:4], adds 0xA0, pushes TX_FIFO
    await एस्_राम_कार्यक्रम_लेखनम्(परीक्ष्यम्, 6, [
        "LOADI 16", "STORE TIMER_L", "LOAD TIMER_L",
        "LOAD PIN_STATE", "LOADIB 0xA0", "ADD", "STORE TX_FIFO",
        "spin:", "JMP spin",
    ])

    await केन्द्र_संचालनम्(परीक्ष्यम्, 0, विरामः=False)
    await Timer(200, unit="ns")
    निर्गमः = int(परीक्ष्यम्.uio_out.value) & 0x0F
    सक्षमता = int(परीक्ष्यम्.uio_oe.value) & 0x0F
    assert सक्षमता == 0x0F and निर्गमः == 0x05, f"Unexpected Core 0 pin state oe={सक्षमता:x} out={निर्गमः:x}"

    # External loopback uio[3:0] -> uio[7:4]
    परीक्ष्यम्.uio_in.value = (निर्गमः << 4)
    await केन्द्र_संचालनम्(परीक्ष्यम्, 6, विरामः=False)
    await Timer(800, unit="ns")

    परिणामः = await एस्_पी_आइ_टीएक्स_पठनम्(परीक्ष्यम्, 6)
    assert परिणामः == 0xA5, f"Expected Core 6 loopback 0xA5, got 0x{परिणामः:02x}"


@cocotb.test()
async def test_सार्वत्रिक_चक्रिय_गणकः(परीक्ष्यम्):
    """Tests SPI-configured 16-bit IBM CRC co-processor fed by Core 9."""
    await घड़ी_आरम्भ(परीक्ष्यम्)
    await सर्व_केन्द्र_विरामः(परीक्ष्यम्)

    # Configure CRC-16/IBM (poly=0x8005, seed=0x0000, xor_out=0x0000, ref_in=1, ref_out=1)
    विन्यासः = [
        (0x60, 0x10), (0x61, 0x05), (0x62, 0x80), (0x63, 0x00), (0x64, 0x00),
        (0x65, 0x00), (0x66, 0x00), (0x67, 0x00), (0x68, 0x00),
        (0x69, 0x00), (0x6A, 0x00), (0x6B, 0x00), (0x6C, 0x00),
        (0x6D, 0x03), (0x6E, 0x01),
    ]
    for आदेशः, मानम् in विन्यासः:
        await एस्_पी_आइ_द्वय_लेखनम्(परीक्ष्यम्, आदेशः, मानम्)

    await एस्_राम_कार्यक्रम_लेखनम्(परीक्ष्यम्, 9, [
        "LOAD RX_FIFO", "STORE CRC_DATA",
        "NOP", "NOP", "NOP", "NOP",
        "LOADI 0x00", "STORE CRC_CTRL", "NOP", "LOAD CRC_DATA", "STORE TX_FIFO",
        "LOADI 0x01", "STORE CRC_CTRL", "NOP", "LOAD CRC_DATA", "STORE TX_FIFO",
        "spin:", "JMP spin",
    ])
    await एस्_पी_आइ_द्वय_लेखनम्(परीक्ष्यम्, 0x19, 0x31)
    await केन्द्र_संचालनम्(परीक्ष्यम्, 9, विरामः=False)
    await Timer(1000, unit="ns")

    अपेक्षितः_निम्नः, अपेक्षितः_उच्चः = सार्वत्रिक_चक्रिय_गणक(0x31, विस्तृतम्=16, बहुपदम्=0x8005, बीजम्=0)
    निम्नः = await एस्_पी_आइ_टीएक्स_पठनम्(परीक्ष्यम्, 9)
    उच्चः = await एस्_पी_आइ_टीएक्स_पठनम्(परीक्ष्यम्, 9)
    अपेक्षितः = (अपेक्षितः_उच्चः << 8) | अपेक्षितः_निम्नः
    प्राप्तः = (उच्चः << 8) | निम्नः
    assert प्राप्तः == अपेक्षितः, f"CRC-16/IBM(0x31) mismatch: exp 0x{अपेक्षितः:04x}, got 0x{प्राप्तः:04x}"


@cocotb.test()
async def test_जे_टैग_संकेत_जननम्(परीक्ष्यम्):
    """Tests Core 2 bit-banging JTAG Test-Logic-Reset (5x TCK with TMS=1 on uio[2:0])."""
    await घड़ी_आरम्भ(परीक्ष्यम्)
    await सर्व_केन्द्र_विरामः(परीक्ष्यम्)

    await एस्_राम_कार्यक्रम_लेखनम्(परीक्ष्यम्, 2, [
        "SET0 0", "SET1 1", "SET0 2", "LOADI 0x07", "STORE PIN_DIR",
        "LOADI 5", "STORE R3",
        "jtag_loop:",
        "SET1 0", "NOP", "SET0 0",
        "LOAD R3", "LOADIB 1", "SUB", "STORE R3", "JMPNZ jtag_loop",
        "LOADI 0xAA", "STORE TX_FIFO",
        "spin:", "JMP spin",
    ])
    await केन्द्र_संचालनम्(परीक्ष्यम्, 2, विरामः=False)

    टीसीके_आरोहणानि = 0
    पूर्व_टीसीके = 0
    for _ in range(120):
        await RisingEdge(परीक्ष्यम्.clk)
        if (int(परीक्ष्यम्.uio_oe.value) & 0x07) == 0x07:
            टीसीके = int(परीक्ष्यम्.uio_out.value) & 1
            टीएमएस = (int(परीक्ष्यम्.uio_out.value) >> 1) & 1
            if टीसीके == 1 and पूर्व_टीसीके == 0:
                assert टीएमएस == 1, "JTAG TMS must stay high for Test-Logic-Reset"
                टीसीके_आरोहणानि += 1
            पूर्व_टीसीके = टीसीके
        if (int(परीक्ष्यम्.uo_out.value) >> 1) & 1:
            break

    assert टीसीके_आरोहणानि == 5, f"Expected 5 JTAG TCK pulses, observed {टीसीके_आरोहणानि}"
    assert (await एस्_पी_आइ_टीएक्स_पठनम्(परीक्ष्यम्, 2)) == 0xAA


@cocotb.test()
async def test_मैनचेस्टर_संकेत_जननम्(परीक्ष्यम्):
    """Tests Core 7 differential Manchester transmission on uio_out[5] for byte 0xA5."""
    await घड़ी_आरम्भ(परीक्ष्यम्)
    await सर्व_केन्द्र_विरामः(परीक्ष्यम्)

    await एस्_राम_कार्यक्रम_लेखनम्(परीक्ष्यम्, 7, [
        "LOADI 0x02", "STORE PIN_DIR",
        "LOADI 0xA5", "STORE R2", "LOADI 8", "STORE R3",
        "manch_loop:",
        "LOAD R2", "SHL", "STORE R2",
        "JMPC bit1",
        "SET0 1", "NOP", "SET1 1", "JMP next_bit",
        "bit1:",
        "SET1 1", "NOP", "SET0 1",
        "next_bit:",
        "LOAD R3", "LOADIB 1", "SUB", "STORE R3", "JMPNZ manch_loop",
        "LOADI 0x5A", "STORE TX_FIFO",
        "spin:", "JMP spin",
    ])
    await केन्द्र_संचालनम्(परीक्ष्यम्, 7, विरामः=False)

    परिवर्तनानि = 0
    पूर्व_स्तरः = None
    for _ in range(160):
        await RisingEdge(परीक्ष्यम्.clk)
        if (int(परीक्ष्यम्.uio_oe.value) >> 5) & 1:
            स्तरः = (int(परीक्ष्यम्.uio_out.value) >> 5) & 1
            if पूर्व_स्तरः is not None and स्तरः != पूर्व_स्तरः:
                परिवर्तनानि += 1
            पूर्व_स्तरः = स्तरः
        if (int(परीक्ष्यम्.uo_out.value) >> 1) & 1:
            break

    assert परिवर्तनानि >= 8, f"Expected >=8 Manchester phase transitions, observed {परिवर्तनानि}"
    assert (await एस्_पी_आइ_टीएक्स_पठनम्(परीक्ष्यम्, 7)) == 0x5A
