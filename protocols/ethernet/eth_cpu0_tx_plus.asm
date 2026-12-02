// ==========================================
// Ethernet CPU 0: TX+ Push-Pull Driver (v2-sram-10core)
// Reads SHARED_1 (1 = TX+ HIGH, 2 = TX+ LOW).
// ==========================================

    LOADI 1
    STORE PIN_DIR

START:
    LOAD SHARED_1      // Hardware stalls until SHARED_1 is valid
    LOADIB 1
    SUB                // ACC = SHARED_1 - 1
    JMPNZ DRIVE_2

DRIVE_1:
    SET1 0             // Drive TX+ HIGH
    JMP DONE

DRIVE_2:
    SET0 0             // Drive TX+ LOW
    NOP                // Balance cycles with JMP DONE
    NOP
    NOP

DONE:
    JMP START
