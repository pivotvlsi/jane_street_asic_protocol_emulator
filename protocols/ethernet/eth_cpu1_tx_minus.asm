// ==========================================
// Ethernet CPU 1: TX- Push-Pull Driver (v2-sram-10core)
// Reads SHARED_1 (1 = TX- LOW, 2 = TX- HIGH).
// ==========================================

    LOADI 2
    STORE PIN_DIR

START:
    LOAD SHARED_1      // Hardware stalls until SHARED_1 is valid
    LOADIB 1
    SUB                // ACC = SHARED_1 - 1
    JMPNZ DRIVE_2

DRIVE_1:
    SET0 1             // Drive TX- LOW
    JMP DONE

DRIVE_2:
    SET1 1             // Drive TX- HIGH
    NOP                // Balance cycles with JMP DONE
    NOP
    NOP

DONE:
    JMP START
