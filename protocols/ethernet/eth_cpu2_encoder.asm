// ==========================================
// Ethernet CPU 2: Manchester Encoder (v2-sram-10core)
// Reads bits from SHARED_0 (0 or 1, stalls until valid).
// Pushes driver states to SHARED_1 for TX+/TX- drivers:
//   State 1 = TX+ HIGH, TX- LOW
//   State 2 = TX+ LOW,  TX- HIGH
// ==========================================

START:
    LOAD SHARED_0      // Stalls until bit arrives from CPU 3
    LOADIB 1
    AND
    JMPNZ BIT_1

BIT_0:
    // First Half: TX+ HIGH (State 1)
    LOADI 1
    STORE SHARED_1
    NOP
    NOP
    NOP
    NOP

    // Second Half: TX+ LOW (State 2)
    LOADI 2
    STORE SHARED_1
    NOP
    NOP
    NOP
    NOP
    JMP START

BIT_1:
    // First Half: TX+ LOW (State 2)
    LOADI 2
    STORE SHARED_1
    NOP
    NOP
    NOP
    NOP

    // Second Half: TX+ HIGH (State 1)
    LOADI 1
    STORE SHARED_1
    NOP
    NOP
    NOP
    NOP
    JMP START
