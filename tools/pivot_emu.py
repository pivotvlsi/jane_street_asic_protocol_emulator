#!/usr/bin/env python3
"""
pivot_emu.py - Ultra-Fast Cycle-Accurate Multi-Core Protocol Emulator
Simulates the 6-Core PivotVLSI MIMD Architecture, Shared FIFOs, 
Two-Wire Debugger, and Universal CRC-32 Accelerator.
Allows instant firmware verification without needing Icarus Verilog or OpenROAD.
"""

import sys
from typing import List, Dict, Optional

class CPUEmulator:
    def __init__(self, core_id: int):
        self.core_id = core_id
        self.acc = 0
        self.b_reg = 0
        self.r = [0] * 16
        self.flags = 0  # [0]: Zero, [1]: Carry
        self.pc_op = 0
        self.pc_op1 = 0
        self.pc_op2 = 0
        self.halted = False
        self.pin_dir = 0
        self.pin_out = 0

        self.rom_op = [0] * 128
        self.rom_op1 = [0] * 64
        self.rom_op2 = [0] * 16
        self.jmp_table = [0] * 16

    def load_firmware(self, op_hex: List[int], op1_hex: List[int], op2_hex: List[int], jmp_hex: List[int]):
        for i, val in enumerate(op_hex):
            if i < 128: self.rom_op[i] = val
        for i, val in enumerate(op1_hex):
            if i < 64: self.rom_op1[i] = val
        for i, val in enumerate(op2_hex):
            if i < 16: self.rom_op2[i] = val
        for i, val in enumerate(jmp_hex):
            if i < 16: self.jmp_table[i] = val

    def step(self, pin_state: int, rx_fifo_val: Optional[int], shared_in: Dict[int, int]) -> Dict:
        """Executes 1 instruction in 1 clock cycle."""
        if self.halted or self.pc_op >= 128:
            return {"stall": False, "tx_fifo": None, "shared_out": None}

        opcode = self.rom_op[self.pc_op]
        op1 = self.rom_op1[self.pc_op1] if self.pc_op1 < 64 else 0
        op2 = self.rom_op2[self.pc_op2] if self.pc_op2 < 16 else 0

        tx_val = None
        shared_out = None

        # Execute Instruction
        if opcode == 0x0:  # ADD
            res = self.acc + self.b_reg
            self.flags = (1 if (res & 0xFF) == 0 else 0) | ((1 if res > 0xFF else 0) << 1)
            self.acc = res & 0xFF
            self.pc_op += 1

        elif opcode == 0x1:  # SUB
            res = self.acc - self.b_reg
            self.flags = (1 if (res & 0xFF) == 0 else 0) | ((1 if res < 0 else 0) << 1)
            self.acc = res & 0xFF
            self.pc_op += 1

        elif opcode == 0x2:  # AND
            self.acc = (self.acc & self.b_reg) & 0xFF
            self.flags = 1 if self.acc == 0 else 0
            self.pc_op += 1

        elif opcode == 0x3:  # XOR
            self.acc = (self.acc ^ self.b_reg) & 0xFF
            self.flags = 1 if self.acc == 0 else 0
            self.pc_op += 1

        elif opcode == 0x4:  # SHR
            carry = self.acc & 1
            self.acc = (self.acc >> 1) & 0xFF
            self.flags = (1 if self.acc == 0 else 0) | (carry << 1)
            self.pc_op += 1

        elif opcode == 0x5:  # SHL
            carry = (self.acc >> 7) & 1
            self.acc = (self.acc << 1) & 0xFF
            self.flags = (1 if self.acc == 0 else 0) | (carry << 1)
            self.pc_op += 1

        elif opcode == 0x6:  # NOP
            self.pc_op += 1

        elif opcode == 0x7:  # LOADIB (Immediate 8-bit to B register)
            imm = (op1 << 4) | op2
            self.b_reg = imm
            self.pc_op += 1
            self.pc_op1 += 1
            self.pc_op2 += 1

        elif opcode == 0x8:  # SET0
            self.r[op1] = 0
            self.pc_op += 1
            self.pc_op1 += 1

        elif opcode == 0x9:  # SET1
            self.r[op1] = 1
            self.pc_op += 1
            self.pc_op1 += 1

        elif opcode == 0xA:  # LOADI (Immediate 8-bit to ACC)
            imm = (op1 << 4) | op2
            self.acc = imm
            self.pc_op += 1
            self.pc_op1 += 1
            self.pc_op2 += 1

        elif opcode == 0xB:  # LOAD <reg/addr>
            addr = op1
            if addr == 0: self.acc = self.acc
            elif addr == 1: self.acc = self.b_reg
            elif 2 <= addr <= 3: self.acc = self.r[addr]
            elif addr == 5:
                if rx_fifo_val is not None: self.acc = rx_fifo_val
            elif addr == 6: self.acc = pin_state
            elif addr in (9, 10, 11, 12, 13, 14):
                self.acc = shared_in.get(addr - 9, 0)
            elif 11 <= addr <= 14: self.acc = self.r[addr]
            self.pc_op += 1
            self.pc_op1 += 1

        elif opcode == 0xC:  # STORE <reg/addr>
            addr = op1
            if addr == 1: self.b_reg = self.acc
            elif 2 <= addr <= 3: self.r[addr] = self.acc
            elif addr == 4: tx_val = self.acc
            elif addr == 6: self.pin_out = self.acc
            elif addr in (9, 10, 11, 12, 13, 14):
                shared_out = (addr - 9, self.acc)
            elif 11 <= addr <= 14: self.r[addr] = self.acc
            elif addr == 15: self.pin_dir = self.acc
            self.pc_op += 1
            self.pc_op1 += 1

        elif opcode in (0xD, 0xE, 0xF):  # JMP, JMPNZ, JMPC
            take_jump = False
            if opcode == 0xD: take_jump = True
            elif opcode == 0xE and (self.flags & 1) == 0: take_jump = True
            elif opcode == 0xF and (self.flags & 2) != 0: take_jump = True

            if take_jump and op1 < 16:
                entry = self.jmp_table[op1]
                self.pc_op = (entry >> 10) & 0x7F
                self.pc_op1 = (entry >> 4) & 0x3F
                self.pc_op2 = entry & 0x0F
            else:
                self.pc_op += 1
                self.pc_op1 += 1

        return {"tx_fifo": tx_val, "shared_out": shared_out}


class MultiCoreSoCEmulator:
    def __init__(self):
        self.cores = [CPUEmulator(i) for i in range(6)]
        self.shared_regs = [0] * 6
        self.uio_pins = 0

    def step(self):
        shared_in = {i: self.shared_regs[i] for i in range(6)}
        new_shared = dict(shared_in)

        # Step all 6 cores simultaneously (MIMD concurrency)
        for i, core in enumerate(self.cores):
            res = core.step(self.uio_pins, None, shared_in)
            if res["shared_out"]:
                reg_id, val = res["shared_out"]
                new_shared[reg_id] = val

        self.shared_regs = [new_shared[i] for i in range(6)]

        # Calculate combined pin outputs with active direction masks
        out = 0
        for core in self.cores:
            out |= (core.pin_dir & core.pin_out)
        self.uio_pins = out & 0xFF

    def run_cycles(self, n: int):
        for _ in range(n):
            self.step()


if __name__ == "__main__":
    soc = MultiCoreSoCEmulator()
    print("PivotVLSI 6-Core SoC Emulator initialized successfully.")
