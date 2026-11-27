#!/usr/bin/env python3
"""
pivot_asm.py - High-Performance Multi-Core Assembler & Firmware Packager
Supports individual core assembly, 6-core multi-image bundling, and C/MicroPython header emission.
Target: PivotVLSI 6-Core Protocol Emulator (Jane Street ASIC Competition)
"""

import sys
import os
import re
import argparse
from typing import Dict, List, Tuple

OPCODES = {
    "ADD": 0x0, "SUB": 0x1, "AND": 0x2, "XOR": 0x3,
    "SHR": 0x4, "SHL": 0x5, "NOP": 0x6, "LOADIB": 0x7,
    "SET0": 0x8, "SET1": 0x9, "LOADI": 0xA, "LOAD": 0xB,
    "STORE": 0xC, "JMP": 0xD, "JMPNZ": 0xE, "JMPC": 0xF
}

REGISTERS = {
    "ACC": 0, "B": 1, "R2": 2, "R3": 3, "TX_FIFO": 4, "RX_FIFO": 5, "PIN_STATE": 6,
    "TIMER_L": 7, "TIMER_H": 8, "FLAGS": 8, "SHARED_0": 9, "SHARED_1": 10,
    "SHARED_2": 11, "SHARED_3": 12, "CRC_DATA": 13, "CRC_CTRL": 14,
    "R4": 11, "R5": 12, "R6": 13, "R7": 14, "PIN_DIR": 15
}

class CoreAssembly:
    def __init__(self, filename: str):
        self.filename = filename
        self.op_stream: List[int] = []
        self.op1_stream: List[int] = []
        self.op2_stream: List[int] = []
        self.jmp_table: List[int] = [0] * 16
        self.labels: Dict[str, Dict[str, int]] = {}
        self.label_ids: Dict[str, int] = {}
        self.next_label_id = 0

    def parse_number(self, val_str: str) -> int:
        val_str = val_str.strip()
        if val_str.startswith("0x") or val_str.startswith("0X"):
            return int(val_str, 16)
        return int(val_str, 10)

    def assemble(self):
        with open(self.filename, 'r', encoding='utf-8') as f:
            raw_lines = f.readlines()

        pc_op = 0
        pc_op1 = 0
        pc_op2 = 0
        parsed_instructions = []

        # Pass 1: Label resolution and pointer calculation
        for line_num, line in enumerate(raw_lines, 1):
            line = re.sub(r'//.*', '', line).strip()
            if not line or line.startswith('[EXPECT:'):
                continue

            # Check for label
            m_label = re.match(r'^([A-Za-z0-9_]+):$', line)
            if m_label:
                lbl = m_label.group(1)
                self.labels[lbl] = {"op": pc_op, "op1": pc_op1, "op2": pc_op2}
                if lbl not in self.label_ids:
                    self.label_ids[lbl] = self.next_label_id
                    self.next_label_id += 1
                continue

            tokens = line.split()
            op = tokens[0].upper()
            if op not in OPCODES:
                raise ValueError(f"Line {line_num}: Unknown opcode '{op}'")

            op_val = OPCODES[op]
            if op_val >= 0xD:
                lbl = tokens[1]
                if lbl not in self.label_ids:
                    self.label_ids[lbl] = self.next_label_id
                    self.next_label_id += 1

            parsed_instructions.append((op, tokens, line_num))

            if op_val <= 0x6:
                pc_op += 1
            elif 0x8 <= op_val <= 0xC and op_val != 0xA:
                pc_op += 1
                pc_op1 += 1
            elif op_val >= 0xD:
                pc_op += 1
                pc_op1 += 1
            elif op_val in (0xA, 0x7):
                pc_op += 1
                pc_op1 += 1
                pc_op2 += 1

        if pc_op > 128:
            print(f"WARNING [{self.filename}]: Program size {pc_op} exceeds 128-nibble op limit!", file=sys.stderr)
        if pc_op1 > 64:
            print(f"WARNING [{self.filename}]: Op1 size {pc_op1} exceeds 64-nibble limit!", file=sys.stderr)
        if pc_op2 > 16:
            print(f"WARNING [{self.filename}]: Op2 size {pc_op2} exceeds 16-nibble limit!", file=sys.stderr)
        if self.next_label_id > 16:
            print(f"WARNING [{self.filename}]: Label count {self.next_label_id} exceeds 16 jump slots!", file=sys.stderr)

        # Pass 2: Instruction binary generation
        for op, tokens, line_num in parsed_instructions:
            op_val = OPCODES[op]
            self.op_stream.append(op_val)

            if 0x8 <= op_val <= 0xC and op_val != 0xA:
                arg = tokens[1].upper()
                if arg in REGISTERS:
                    val = REGISTERS[arg]
                else:
                    try:
                        val = self.parse_number(arg)
                    except ValueError:
                        raise ValueError(f"Line {line_num}: Unknown register/value '{arg}'")
                self.op1_stream.append(val & 0xF)

            elif op_val >= 0xD:
                lbl = tokens[1]
                if lbl not in self.label_ids:
                    raise ValueError(f"Line {line_num}: Unresolved jump target '{lbl}'")
                self.op1_stream.append(self.label_ids[lbl] & 0xF)

            elif op_val in (0xA, 0x7):
                arg = tokens[1]
                imm = self.parse_number(arg) & 0xFF
                nib_high = (imm >> 4) & 0xF
                nib_low = imm & 0xF
                self.op1_stream.append(nib_high)
                self.op2_stream.append(nib_low)

        # Build jump table: {pc_op[6:0], pc_op1[5:0], pc_op2[3:0]}
        for lbl, lid in self.label_ids.items():
            if lbl in self.labels and lid < 16:
                p_op = self.labels[lbl]["op"] & 0x7F
                p_op1 = self.labels[lbl]["op1"] & 0x3F
                p_op2 = self.labels[lbl]["op2"] & 0x0F
                packed = (p_op << 10) | (p_op1 << 4) | p_op2
                self.jmp_table[lid] = packed

    def dump_hex(self, base_name: str):
        with open(f"{base_name}_op.hex", 'w') as f:
            for v in self.op_stream:
                f.write(f"{v:X}\n")
        with open(f"{base_name}_op1.hex", 'w') as f:
            for v in self.op1_stream:
                f.write(f"{v:X}\n")
        with open(f"{base_name}_op2.hex", 'w') as f:
            for v in self.op2_stream:
                f.write(f"{v:X}\n")
        with open(f"{base_name}_jmp.hex", 'w') as f:
            for v in self.jmp_table:
                f.write(f"{v:05X}\n")


def bundle_firmware(core_files: List[str], output_bundle: str):
    """Packages up to 6 core assemblies into a single structured binary/header file."""
    cores_data = []
    for idx, path in enumerate(core_files):
        if path:
            asm = CoreAssembly(path)
            asm.assemble()
            cores_data.append((idx, asm))

    # Emit C header for RP2040 Pico Bridge
    with open(output_bundle + ".h", 'w') as f:
        f.write("/* Auto-generated by pivot_asm.py for PivotVLSI 6-Core Protocol Emulator */\n")
        f.write("#ifndef FIRMWARE_BUNDLE_H\n#define FIRMWARE_BUNDLE_H\n\n#include <stdint.h>\n\n")
        for idx, asm in cores_data:
            f.write(f"// --- Core {idx} Program ---\n")
            f.write(f"static const uint8_t CORE{idx}_OP[{len(asm.op_stream)}] = {{{', '.join(f'0x{x:X}' for x in asm.op_stream)}}};\n")
            f.write(f"static const uint8_t CORE{idx}_OP1[{len(asm.op1_stream)}] = {{{', '.join(f'0x{x:X}' for x in asm.op1_stream)}}};\n")
            f.write(f"static const uint8_t CORE{idx}_OP2[{len(asm.op2_stream)}] = {{{', '.join(f'0x{x:X}' for x in asm.op2_stream)}}};\n")
            f.write(f"static const uint32_t CORE{idx}_JMP[16] = {{{', '.join(f'0x{x:05X}' for x in asm.jmp_table)}}};\n\n")
        f.write("#endif // FIRMWARE_BUNDLE_H\n")

    print(f"Successfully packaged {len(cores_data)} cores into {output_bundle}.h")


def main():
    parser = argparse.ArgumentParser(description="PivotVLSI Multi-Core Assembler (Jane Street Competition)")
    parser.add_argument("asm_files", nargs="+", help="Assembly file(s) (.asm)")
    parser.add_argument("-o", "--output", help="Base name for output files", default=None)
    parser.add_argument("--bundle", action="store_true", help="Bundle up to 6 core files into a unified firmware package")
    args = parser.parse_args()

    if args.bundle:
        out_name = args.output if args.output else "firmware_bundle"
        bundle_firmware(args.asm_files, out_name)
    else:
        for f in args.asm_files:
            out_name = args.output if args.output else os.path.splitext(f)[0]
            asm = CoreAssembly(f)
            asm.assemble()
            asm.dump_hex(out_name)
            print(f"Compiled {f} -> {out_name}_*.hex (OP: {len(asm.op_stream)}, OP1: {len(asm.op1_stream)}, OP2: {len(asm.op2_stream)})")

if __name__ == "__main__":
    main()
