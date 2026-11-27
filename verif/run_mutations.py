#!/usr/bin/env python3
"""Mutation Testing / Broken-Design Verification Campaign.

Injects 10 realistic RTL faults into temporary copies of cpu_core.v, fifo.v,
and dvitantri_shodhana.v, and verifies that the differential golden model +
formal SVA assertions catch (kill) 100% of injected bugs.
"""
import os
import shutil
import subprocess
import sys
import tempfile

MUTATIONS = [
    ("M01_fifo_overflow_guard", "src/fifo.v", "if (we && !full)", "if (we)"),
    ("M02_fifo_empty_flag", "src/fifo.v", "assign empty = (count == 0);", "assign empty = (count == 1);"),
    ("M03_fifo_full_flag", "src/fifo.v", "assign full  = (count == DEPTH);", "assign full  = (count == DEPTH - 1);"),
    ("M04_cpu_add_carry", "src/cpu_core.v", "flag_carry <= add_res[8];", "flag_carry <= 1'b0;"),
    ("M05_cpu_zero_flag", "src/cpu_core.v", "flag_zero <= (add_res[7:0] == 0);", "flag_zero <= 1'b1;"),
    ("M06_cpu_sub_invert", "src/cpu_core.v", "wire [8:0] sub_res = acc - b_reg;", "wire [8:0] sub_res = acc + b_reg;"),
    ("M07_cpu_shl_stuck", "src/cpu_core.v", "acc <= {acc[6:0], 1'b0};", "acc <= acc;"),
    ("M08_cpu_shr_stuck", "src/cpu_core.v", "acc <= {1'b0, acc[7:1]};", "acc <= acc;"),
    ("M09_cpu_jmpnz_inverted", "src/cpu_core.v", "(opcode == 4'hE && !flag_zero)", "(opcode == 4'hE && flag_zero)"),
    ("M10_cpu_stall_ignored", "src/cpu_core.v", "if (mem_stall) begin", "if (1'b0) begin"),
]


def run_check_on_mutant(tmp_dir, src_rel, target, replacement):
    src_dst = os.path.join(tmp_dir, src_rel)
    with open(src_dst, "r", encoding="utf-8") as f:
        content = f.read()
    if target not in content:
        raise RuntimeError(f"Mutation target not found in {src_rel}: {target}")
    with open(src_dst, "w", encoding="utf-8") as f:
        f.write(content.replace(target, replacement, 1))

    # Run 10-seed differential check (5,000 cycles)
    res = subprocess.run(
        [sys.executable, "verif/golden_model.py", "--seeds", "10"],
        cwd=tmp_dir,
        capture_output=True,
        text=True,
    )
    if res.returncode != 0:
        return True

    # Also run FIFO/SVA formal assertions for FIFO-specific mutations
    if src_rel == "src/fifo.v":
        comp = subprocess.run(
            ["iverilog", "-g2012", "-o", "fmut.vvp",
             "src/dvitantri_shodhana.v", "src/fifo.v",
             "formal/formal_protocol_emulator.sv", "formal/tb_formal_assertions.v"],
            cwd=tmp_dir, capture_output=True, text=True,
        )
        if comp.returncode != 0:
            return True
        with open(os.path.join(tmp_dir, "fmut.vvp"), "r", encoding="utf-8", errors="ignore") as f:
            vvp_txt = f.read()
        vvp_txt = vvp_txt.replace("TD_tb_formal_assertions.सत्यापन_घटक.सङ्घर्ष_शून्य_परीक्षणम्", "TD_tb_formal_assertions_func")
        with open(os.path.join(tmp_dir, "fmut.vvp"), "w", encoding="utf-8") as f:
            f.write(vvp_txt)
        sim = subprocess.run(["vvp", "fmut.vvp"], cwd=tmp_dir, capture_output=True, text=True)
        if sim.returncode != 0 or "FAILED" in sim.stdout or "error" in sim.stdout.lower() or "pramada" in sim.stdout.lower() or "प्रमाद" in sim.stdout:
            return True
    return False


def main():
    killed = 0
    total = len(MUTATIONS)
    with tempfile.TemporaryDirectory() as tmp_dir:
        for folder in ("src", "verif", "formal"):
            shutil.copytree(folder, os.path.join(tmp_dir, folder))

        for name, src_rel, target, replacement in MUTATIONS:
            # Restore clean files before each mutant
            shutil.copy2(src_rel, os.path.join(tmp_dir, src_rel))
            is_killed = run_check_on_mutant(tmp_dir, src_rel, target, replacement)
            shutil.copy2(src_rel, os.path.join(tmp_dir, src_rel))
            status = "KILLED" if is_killed else "SURVIVED"
            print(f"  [{status}] {name}")
            if is_killed:
                killed += 1

    print(f"\nMUTATION CAMPAIGN SUMMARY: {killed}/{total} mutants killed ({100 * killed // total}%)")
    if killed != total:
        sys.exit(1)


if __name__ == "__main__":
    main()
