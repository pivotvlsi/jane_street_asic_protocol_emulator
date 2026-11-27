#!/usr/bin/env python3
"""Independent Golden Model & Randomized Differential Verification (v2 2-Stage Pipeline).

Simulates unified 16-bit instructions on 256x16 SRAM with 2-stage IF->EX
pipelining, 1-cycle branch flush, and stall skid buffer, comparing 10,000+
cycles 1:1 against Icarus Verilog RTL.
"""
import argparse
import os
import random
import subprocess
import sys


class GoldenCoreV2:
    def __init__(self, mem):
        self.mem = mem
        self.pc_if = 0
        self.flush_ex = True
        self.skid_valid = False
        self.skid_inst = 0x6000
        self.sram_dout = 0
        self.acc = 0
        self.b = 0
        self.r2 = 0
        self.r3 = 0
        self.fz = 0
        self.fc = 0
        self.pin_out = 0
        self.pin_dir = 0
        self.rx_fifo = []
        self.tx_fifo = []

    def step(self, pin_state, rx_push=None, tx_pop=False):
        active_inst = 0x6000 if self.flush_ex else (self.skid_inst if self.skid_valid else self.sram_dout)
        opcode = (active_inst >> 12) & 0xF
        op1 = (active_inst >> 8) & 0xF
        imm8 = active_inst & 0xFF

        active_exec = not self.flush_ex
        is_int = (op1 <= 3) or (op1 == 8) or (op1 == 0xF)
        mem_we = (opcode == 0xC) and (not is_int or op1 == 8) and active_exec
        mem_re = (opcode == 0xB) and (not is_int) and active_exec

        rx_empty = len(self.rx_fifo) == 0
        tx_full = len(self.tx_fifo) >= 8
        tx_empty = len(self.tx_fifo) == 0

        mem_stall = (mem_re and op1 == 0x5 and rx_empty) or (mem_we and op1 == 0x4 and tx_full)
        mem_rdata = (0 if rx_empty else self.rx_fifo[0]) if op1 == 0x5 else ((pin_state & 0xF) if op1 == 0x6 else 0)

        take_branch = active_exec and (
            opcode == 0xD or (opcode == 0xE and self.fz == 0) or (opcode == 0xF and self.fc == 1)
        )

        inst_ren = not mem_stall
        next_sram_dout = self.mem[self.pc_if] if inst_ren else self.sram_dout

        tx_we_ev = 1 if (mem_we and op1 == 4 and not tx_full) else 0
        tx_wdata_ev = (self.acc & 0xFF) if tx_we_ev else 0

        n_acc, n_b, n_r2, n_r3 = self.acc, self.b, self.r2, self.r3
        n_fz, n_fc = self.fz, self.fc
        n_pout, n_pdir = self.pin_out, self.pin_dir

        if mem_stall:
            if not self.skid_valid and not self.flush_ex:
                self.skid_inst = self.sram_dout
                self.skid_valid = True
        else:
            self.skid_valid = False
            if not self.flush_ex:
                if opcode == 0x0:
                    res = self.acc + self.b
                    n_acc, n_fc, n_fz = res & 0xFF, (res >> 8) & 1, int((res & 0xFF) == 0)
                elif opcode == 0x1:
                    res = (self.acc - self.b) & 0x1FF
                    n_acc, n_fc, n_fz = res & 0xFF, (res >> 8) & 1, int((res & 0xFF) == 0)
                elif opcode == 0x2:
                    n_acc = self.acc & self.b
                    n_fz = int(n_acc == 0)
                elif opcode == 0x3:
                    n_acc = self.acc ^ self.b
                    n_fz = int(n_acc == 0)
                elif opcode == 0x4:
                    n_fc = self.acc & 1
                    n_acc = self.acc >> 1
                    n_fz = int(n_acc == 0)
                elif opcode == 0x5:
                    n_fc = (self.acc >> 7) & 1
                    n_acc = (self.acc << 1) & 0xFF
                    n_fz = int(n_acc == 0)
                elif opcode == 0x7:
                    n_b = imm8
                elif opcode == 0x8:
                    n_pout &= ~(1 << (op1 & 3))
                elif opcode == 0x9:
                    n_pout |= 1 << (op1 & 3)
                elif opcode == 0xA:
                    n_acc = imm8
                    n_fz = int(n_acc == 0)
                elif opcode == 0xB:
                    if is_int:
                        if op1 == 0:
                            n_fz = int(self.acc == 0)
                        elif op1 == 1:
                            n_acc, n_fz = self.b, int(self.b == 0)
                        elif op1 == 2:
                            n_acc, n_fz = self.r2, int(self.r2 == 0)
                        elif op1 == 3:
                            n_acc, n_fz = self.r3, int(self.r3 == 0)
                        elif op1 == 8:
                            val = (self.fc << 1) | self.fz
                            n_acc, n_fz = val, int(val == 0)
                        elif op1 == 0xF:
                            val = ((pin_state & 0xF) << 4) | (self.pin_dir & 0xF)
                            n_acc, n_fz = val, int(val == 0)
                    else:
                        n_acc = mem_rdata
                        n_fz = int(n_acc == 0)
                elif opcode == 0xC and is_int:
                    if op1 == 1:
                        n_b = self.acc
                    elif op1 == 2:
                        n_r2 = self.acc
                    elif op1 == 3:
                        n_r3 = self.acc
                    elif op1 == 0xF:
                        n_pdir = self.acc & 0xF

            if take_branch:
                self.pc_if = imm8
                self.flush_ex = True
            else:
                self.pc_if = (self.pc_if + 1) & 0xFF
                self.flush_ex = False

        if rx_push is not None and len(self.rx_fifo) < 8:
            self.rx_fifo.append(rx_push & 0xFF)
        if mem_re and op1 == 0x5 and not rx_empty:
            self.rx_fifo.pop(0)
        if tx_we_ev:
            self.tx_fifo.append(tx_wdata_ev)
        if tx_pop and not tx_empty:
            self.tx_fifo.pop(0)

        self.sram_dout = next_sram_dout
        self.acc, self.b, self.r2, self.r3 = n_acc, n_b, n_r2, n_r3
        self.fz, self.fc = n_fz, n_fc
        self.pin_out, self.pin_dir = n_pout & 0xF, n_pdir & 0xF

        return (self.pc_if, self.acc, self.b, (self.fc << 1) | self.fz, self.pin_out, self.pin_dir, tx_wdata_ev, tx_we_ev)


def gen_random_program(rng):
    mem = [0x6000] * 256
    mem[0] = 0xA000  # LOADI 0
    mem[1] = 0xC200  # STORE R2
    mem[2] = 0xC300  # STORE R3
    mem[3] = 0xB500  # LOAD RX_FIFO
    for i in range(4, 240):
        op = rng.choice([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 0xA, 0xB, 0xC, 0xD, 0xE, 0xF])
        if op <= 0x6:
            mem[i] = op << 12
        elif op in (0x7, 0xA):
            mem[i] = (op << 12) | rng.randint(0, 255)
        elif op in (0x8, 0x9):
            mem[i] = (op << 12) | (rng.randint(0, 7) << 8)
        elif op == 0xB:
            reg = rng.choice([0, 1, 2, 3, 5, 6, 15])
            mem[i] = (op << 12) | (reg << 8)
        elif op == 0xC:
            reg = rng.choice([1, 2, 3, 4, 15])
            mem[i] = (op << 12) | (reg << 8)
        else:
            tgt = rng.randint(0, 40)
            mem[i] = (op << 12) | tgt
    mem[240] = 0xD000  # JMP 0
    return mem


def write_hex(path, vals, width):
    with open(path, "w") as f:
        for v in vals:
            f.write(f"{v:0{width}x}\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--seeds", type=int, default=20)
    args = parser.parse_args()

    os.makedirs("verif", exist_ok=True)
    subprocess.run(
        ["iverilog", "-g2012", "-DSIM", "-o", "verif/diff_cosim.vvp",
         "verif/RM_IHPSG13_1P_256x16_c2_bm_bist_sim.v",
         "src/cpu_core.v", "src/decoder.v", "src/fifo.v", "src/timer.v", "verif/tb_diff_cosim.v"],
        check=True,
    )

    total_cycles = 0
    for seed in range(args.seeds):
        rng = random.Random(2000 + seed)
        mem = gen_random_program(rng)
        stim_pin = [rng.randint(0, 255) for _ in range(1024)]
        stim_rx = [rng.randint(0, 255) for _ in range(1024)]

        write_hex("verif/tmp_inst.hex", mem, 4)
        write_hex("verif/tmp_pin.hex", stim_pin, 2)
        write_hex("verif/tmp_rx.hex", stim_rx, 2)

        subprocess.run(["vvp", "verif/diff_cosim.vvp"], check=True, stdout=subprocess.DEVNULL)

        model = GoldenCoreV2(mem)
        with open("verif/rtl_trace.txt") as f:
            lines = f.read().splitlines()

        for cyc, line in enumerate(lines):
            parts = line.split()
            rtl_tuple = tuple(int(x, 16) for x in parts[1:])
            rx_push = stim_rx[cyc] if (20 <= cyc < 84) else None
            tx_pop = (len(model.tx_fifo) > 0) and (cyc % 3 == 0)
            exp_tuple = model.step(stim_pin[cyc], rx_push=rx_push, tx_pop=tx_pop)
            if rtl_tuple != exp_tuple:
                print(f"MISMATCH at seed={seed}, cycle={cyc}: RTL={rtl_tuple} vs GOLDEN={exp_tuple}")
                sys.exit(1)
            total_cycles += 1

    print(f"V2 PIPELINED SRAM DIFFERENTIAL VERIFICATION PASSED: {args.seeds} seeds, {total_cycles} cycle-accurate comparisons, 0 mismatches!")


if __name__ == "__main__":
    main()
