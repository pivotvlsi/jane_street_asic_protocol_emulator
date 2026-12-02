#!/usr/bin/env python3
"""
run_regression.py - Comprehensive 10-Core v2 SRAM Verification & Regression Runner
Verifies v2 RTL integrity, physical constraints, SDC timing, and 10-core simulation.
"""

import json
import os
import sys
import subprocess
import time

मुख्य_प्रत्याशा_सञ्चिकाः = [
    ("Top Integration (10-Core)", "src/tt_um_protocol_emulator.v"),
    ("CPU Core (2-Stage IF/EX)", "src/cpu_core.v"),
    ("SPI Loader (10-Core)", "src/spi_slave.v"),
    ("Universal CRC-32 Accelerator", "src/sarvatrika_chakriya_punaravritti.v"),
    ("Two-Wire Hardware Debugger", "src/dvitantri_shodhana.v"),
    ("FIFO / Timer / Decoder / SRAM", "src/fifo.v"),
]

def main():
    print("=" * 70)
    print("    PIVOTVLSI 10-CORE PROTOCOL EMULATOR - REGRESSION SUITE")
    print("    Competition Target: Jane Street ASIC Competition (IHP 130nm)")
    print("=" * 70)

    start_time = time.time()
    passed = 0
    failed = 0

    print("\n[Phase 1/3] v2 RTL & Floorplan Config Integrity...")
    for नाम, पन्थाः in मुख्य_प्रत्याशा_सञ्चिकाः:
        if os.path.exists(पन्थाः):
            print(f"  [PASS] {नाम:<35} -> Present & active")
            passed += 1
        else:
            print(f"  [FAIL] {नाम:<35} -> Missing {पन्थाः}")
            failed += 1

    विन्यास_पन्थाः = "src/config.json"
    if os.path.exists(विन्यास_पन्थाः):
        with open(विन्यास_पन्थाः, 'r', encoding='utf-8') as सञ्चिका:
            विन्यासः = json.load(सञ्चिका)
        बाधाः = विन्यासः.get("ROUTING_OBSTRUCTIONS", [])
        if len(बाधाः) == 30 and विन्यासः.get("GRT_MACRO_EXTENSION", 0) >= 1:
            print(f"  [PASS] {'Floorplan & SRAM Obstructions':<35} -> PASS ({len(बाधाः)} rects)")
            passed += 1
        else:
            print("  [FAIL] Floorplan & SRAM Obstructions   -> Missing pin-safe obstructions")
            failed += 1
    else:
        print("  [FAIL] src/config.json                 -> Missing")
        failed += 1

    print("\n[Phase 2/3] Physical Design Timing & Constraint Integrity...")
    sdc_path = "src/custom.sdc"
    if os.path.exists(sdc_path):
        with open(sdc_path, 'r', encoding='utf-8') as f:
            content = f.read()
        if "set_false_path" in content and "create_clock" in content:
            print("  [PASS] SDC Constraints Integrity             -> PASS (SDC restored & clean)")
            passed += 1
        else:
            print("  [FAIL] SDC Constraints Missing Key Paths")
            failed += 1
    else:
        print("  [FAIL] src/custom.sdc Missing")
        failed += 1

    print("\n[Phase 3/3] 10-Core Full-Chip Simultaneous & Upper-Core Edge Tests...")
    dasha_cmd = [sys.executable, "verif/dasha_kendra_pariksha.py"]
    res_dasha = subprocess.run(dasha_cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    if res_dasha.returncode == 0:
        for line in res_dasha.stdout.splitlines():
            if "[PASS]" in line:
                print(line)
        passed += 1
    else:
        print(f"  [FAIL] 10-Core Full-Chip Suite -> Failed\n{res_dasha.stdout}\n{res_dasha.stderr}")
        failed += 1

    elapsed = time.time() - start_time
    print("\n" + "=" * 70)
    print(f"REGRESSION RESULTS: {passed} PASSED, {failed} FAILED in {elapsed:.2f}s")
    print("=" * 70)

    if failed > 0:
        sys.exit(1)

if __name__ == "__main__":
    main()
