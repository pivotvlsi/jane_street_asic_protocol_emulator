"""
bridge_pico.py - MicroPython Host Bridge for Raspberry Pi Pico & Tiny Tapeout Demo Board
Target: PivotVLSI 10-Core v2 Protocol Emulator (Jane Street ASIC Competition)

Connects to host PC via USB CDC Serial and bridges high-level JSON/Text commands
to high-speed hardware SPI (ui_in[0:2], 0x00..0x09 SRAM, 0x10..0x19 RX, 0x20..0x29 TX)
and the 16-bit Two-Wire Debugger (ui_in[2:3], uo[7]).
"""

import sys
import time
from machine import Pin, SPI

# Pin assignments on Tiny Tapeout Demo Board (RP2040)
# ui_in[0]: SPI CS (Active Low)
# ui_in[1]: SPI SCLK
# ui_in[2]: SPI MOSI / DBG DIN
# ui_in[3]: DBG SCLK
# uo[7]:    DBG DOUT
PIN_SPI_CS   = 16
PIN_SPI_SCLK = 17
PIN_SPI_MOSI = 18
PIN_DBG_SCLK = 19
PIN_DBG_DOUT = 20

class PivotBridge:
    def __init__(self):
        self.cs = Pin(PIN_SPI_CS, Pin.OUT, value=1)
        self.dbg_sclk = Pin(PIN_DBG_SCLK, Pin.OUT, value=0)
        self.dbg_din = Pin(PIN_SPI_MOSI, Pin.OUT, value=0)
        self.dbg_dout = Pin(PIN_DBG_DOUT, Pin.IN)

        # Hardware SPI at up to 10 MHz
        self.spi = SPI(0, baudrate=10_000_000, polarity=0, phase=0,
                       sck=Pin(PIN_SPI_SCLK), mosi=Pin(PIN_SPI_MOSI))

    def spi_write_bytes(self, payload: list):
        self.cs.value(0)
        self.spi.write(bytes(b & 0xFF for b in payload))
        self.cs.value(1)

    def load_sram(self, core_id: int, data_bytes: list):
        """Halt target core, flash 16-bit instruction stream into Core 0..9 SRAM (SPI cmd 0x00..0x09), and resume."""
        if not (0 <= core_id <= 9):
            raise ValueError("core_id must be 0..9")
        self.halt_core(core_id)
        self.spi_write_bytes([core_id & 0x0F] + data_bytes)
        self.resume_core(core_id)

    def write_rx_fifo(self, core_id: int, byte_val: int):
        """Pushes one byte into Core 0..9 RX FIFO (SPI cmd 0x10..0x19)."""
        if not (0 <= core_id <= 9):
            raise ValueError("core_id must be 0..9")
        self.spi_write_bytes([0x10 | (core_id & 0x0F), byte_val & 0xFF])

    def read_tx_fifo(self, core_id: int) -> int:
        """Reads one byte from Core 0..9 TX FIFO (SPI cmd 0x20..0x29)."""
        if not (0 <= core_id <= 9):
            raise ValueError("core_id must be 0..9")
        rx = bytearray(2)
        self.cs.value(0)
        self.spi.write_readinto(bytes([0x20 | (core_id & 0x0F), 0x00]), rx)
        self.cs.value(1)
        return rx[1]

    def dbg_clock_bit(self, din_val: int) -> int:
        self.dbg_din.value(din_val & 1)
        self.dbg_sclk.value(1)
        dout_val = self.dbg_dout.value()
        self.dbg_sclk.value(0)
        return dout_val

    def dbg_send_frame16(self, frame: int, read_resp: bool = True) -> int:
        """Shifts a 16-bit command frame MSB-first and optionally reads an 8-bit response."""
        for i in range(15, -1, -1):
            self.dbg_clock_bit((frame >> i) & 1)
        if not read_resp:
            return 0
        val = 0
        for _ in range(8):
            val = (val << 1) | self.dbg_clock_bit(0)
        return val

    def halt_core(self, core_id: int):
        """Halts one core via 16-bit Two-Wire Debugger (cmd=01, halt=1)."""
        if not (0 <= core_id <= 9):
            raise ValueError("core_id must be 0..9")
        frame = (0b01 << 14) | ((core_id & 0x0F) << 10) | 1
        self.dbg_send_frame16(frame, read_resp=False)

    def resume_core(self, core_id: int):
        """Resumes one core via 16-bit Two-Wire Debugger (cmd=01, halt=0)."""
        if not (0 <= core_id <= 9):
            raise ValueError("core_id must be 0..9")
        frame = (0b01 << 14) | ((core_id & 0x0F) << 10) | 0
        self.dbg_send_frame16(frame, read_resp=False)

    def halt_cores(self):
        """Halts all 10 cores via 16-bit Two-Wire Debugger."""
        for cid in range(10):
            self.halt_core(cid)

    def resume_cores(self):
        """Resumes all 10 cores via 16-bit Two-Wire Debugger."""
        for cid in range(10):
            self.resume_core(cid)

    def read_core_register(self, core_id: int, reg_addr: int) -> int:
        """Reads an 8-bit register from Core 0..9 (cmd=10)."""
        if not (0 <= core_id <= 9):
            raise ValueError("core_id must be 0..9")
        frame = (0b10 << 14) | ((core_id & 0x0F) << 10) | ((reg_addr & 0x0F) << 6)
        return self.dbg_send_frame16(frame)

    def read_core_pc(self, core_id: int) -> int:
        """Reads the 8-bit program counter from Core 0..9 (cmd=11)."""
        if not (0 <= core_id <= 9):
            raise ValueError("core_id must be 0..9")
        frame = (0b11 << 14) | ((core_id & 0x0F) << 10)
        return self.dbg_send_frame16(frame)

    def read_core_registers(self, core_id: int) -> dict:
        """Reads ACC (0x0), B (0x1), FLAGS (0x8), and PC (cmd=11) via 16-bit debugger."""
        return {
            "acc": self.read_core_register(core_id, 0x0),
            "b": self.read_core_register(core_id, 0x1),
            "flags": self.read_core_register(core_id, 0x8),
            "pc": self.read_core_pc(core_id),
        }


def main():
    bridge = PivotBridge()
    print('{"status": "ready", "bridge": "PivotVLSI 10-Core v2 RP2040 Host Bridge", "version": "2.0"}')

    while True:
        line = sys.stdin.readline()
        if not line:
            time.sleep_ms(10)
            continue
        line = line.strip()
        if not line:
            continue

        parts = line.split()
        cmd = parts[0].upper()

        if cmd == "PING":
            print('{"status": "ok", "msg": "PONG"}')
        elif cmd == "HALT":
            bridge.halt_cores()
            print('{"status": "ok", "msg": "all 10 cores halted"}')
        elif cmd == "RESUME":
            bridge.resume_cores()
            print('{"status": "ok", "msg": "all 10 cores running"}')
        elif cmd == "READ_CORE":
            cid = int(parts[1]) if len(parts) > 1 else 0
            state = bridge.read_core_registers(cid)
            print(f'{{"status": "ok", "core": {cid}, "state": {state}}}')
        elif cmd == "RX_WRITE" and len(parts) >= 3:
            cid = int(parts[1])
            val = int(parts[2], 16)
            bridge.write_rx_fifo(cid, val)
            print(f'{{"status": "ok", "core": {cid}, "rx_byte": {val}}}')
        elif cmd == "TX_READ" and len(parts) >= 2:
            cid = int(parts[1])
            val = bridge.read_tx_fifo(cid)
            print(f'{{"status": "ok", "core": {cid}, "tx_byte": {val}}}')
        else:
            print(f'{{"status": "error", "msg": "Unknown command {cmd}"}}')


if __name__ == "__main__":
    main()
