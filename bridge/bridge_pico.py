"""
bridge_pico.py - MicroPython Host Bridge for Raspberry Pi Pico & Tiny Tapeout Demo Board
Target: PivotVLSI 6-Core Protocol Emulator (Jane Street ASIC Competition)

Connects to host PC via USB CDC Serial and bridges high-level JSON/Text commands
to high-speed hardware SPI (ui_in[0:2]) and the Two-Wire Debugger (ui_in[2:3], uo[7]).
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

    def spi_write_byte(self, byte_val: int):
        self.cs.value(0)
        self.spi.write(bytes([byte_val & 0xFF]))
        self.cs.value(1)

    def load_stream(self, core_id: int, stream_type: int, data_bytes: list):
        """
        Flashes firmware stream into specified core:
        stream_type: 0 = OP, 1 = OP1, 2 = OP2, 3 = JMP
        """
        # SPI Header: [Command Byte = (core_id << 4) | (stream_type << 2)]
        cmd = (core_id << 4) | ((stream_type & 0x3) << 2)
        self.cs.value(0)
        self.spi.write(bytes([cmd]))
        self.spi.write(bytes(data_bytes))
        self.cs.value(1)

    def dbg_clock_bit(self, din_val: int) -> int:
        self.dbg_din.value(din_val & 1)
        self.dbg_sclk.value(1)
        dout_val = self.dbg_dout.value()
        self.dbg_sclk.value(0)
        return dout_val

    def dbg_send_cmd(self, cmd_byte: int, read_len: int = 0) -> list:
        # Shift out 8-bit command
        for i in range(7, -1, -1):
            self.dbg_clock_bit((cmd_byte >> i) & 1)
            
        # Shift in read response
        rx_data = []
        for _ in range(read_len):
            val = 0
            for i in range(7, -1, -1):
                bit = self.dbg_clock_bit(0)
                val = (val << 1) | bit
            rx_data.append(val)
        return rx_data

    def halt_cores(self, mask: int = 0x3F):
        # 0x01 = Halt Core Command
        self.dbg_send_cmd(0x80 | (mask & 0x3F))

    def resume_cores(self):
        # 0x00 = Resume Core Command
        self.dbg_send_cmd(0x00)

    def read_core_registers(self, core_id: int) -> dict:
        """Reads back real silicon state (ACC, B, FLAGS, PC) via Two-Wire Debugger."""
        cmd = 0x40 | (core_id & 0x7)
        resp = self.dbg_send_cmd(cmd, read_len=4)
        if len(resp) >= 4:
            return {
                "acc": resp[0],
                "b": resp[1],
                "flags": resp[2],
                "pc": resp[3]
            }
        return {}


def main():
    bridge = PivotBridge()
    print('{"status": "ready", "bridge": "PivotVLSI 6-Core RP2040 Host Bridge", "version": "1.0"}')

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
            print('{"status": "ok", "msg": "all cores halted"}')
        elif cmd == "RESUME":
            bridge.resume_cores()
            print('{"status": "ok", "msg": "all cores running"}')
        elif cmd == "READ_CORE":
            cid = int(parts[1]) if len(parts) > 1 else 0
            state = bridge.read_core_registers(cid)
            print(f'{{"status": "ok", "core": {cid}, "state": {state}}}')
        else:
            print(f'{{"status": "error", "msg": "Unknown command {cmd}"}}')

if __name__ == "__main__":
    main()
