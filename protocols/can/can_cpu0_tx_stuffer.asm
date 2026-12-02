// ==========================================
// CAN 2.0A/B TX Driver with 5-Bit Stuffing (v2-sram-10core)
// Pin 0 (CAN_TX): 0 = Dominant, 1 = Recessive (idle)
// Scratch: SHARED_0 = last polarity, SHARED_1 = consecutive count
// ==========================================

INIT:
    LOADI 1            // Pin 0=Out, Pin 1=In
    STORE PIN_DIR

MAIN_LOOP:
    SET1 0             // Recessive idle
    LOAD RX_FIFO
    STORE R2
    SET0 0             // Dominant SOF
    LOADI 10
    STORE TIMER_L
SOF_WAIT:
    LOAD TIMER_L
    JMPNZ SOF_WAIT

    LOADI 8
    STORE R3           // 8 bits MSB-first
    LOADI 0
    STORE SHARED_0     // Last bit polarity (0)
    STORE SHARED_1     // Consecutive identical count (0)

BIT_LOOP:
    LOAD R2
    SHL                // MSB -> Carry
    STORE R2
    JMPC SEND_ONE

    SET0 0
    LOADI 0
    JMP CHECK_STUFF

SEND_ONE:
    SET1 0
    LOADI 1

CHECK_STUFF:
    STORE B            // B = current bit (0 or 1)
    LOAD SHARED_0
    STORE SHARED_0
    XOR
    JMPNZ RESET_CNT
    LOAD SHARED_1
    LOADIB 1
    ADD
    STORE SHARED_1
    JMP BIT_WAIT
RESET_CNT:
    LOAD B             // Restore current bit from B
    STORE SHARED_0
    LOADI 1
    STORE SHARED_1

BIT_WAIT:
    LOADI 10
    STORE TIMER_L
WAIT_B:
    LOAD TIMER_L
    JMPNZ WAIT_B

    // Check if SHARED_1 == 5 -> insert stuffed opposite bit
    LOAD SHARED_1
    STORE SHARED_1
    LOADIB 5
    SUB
    JMPNZ NEXT_BIT

    LOAD SHARED_0
    JMPNZ STUFF_ZERO
    SET1 0
    LOADI 1
    JMP STUFF_DONE
STUFF_ZERO:
    SET0 0
    LOADI 0
STUFF_DONE:
    STORE SHARED_0
    LOADI 1
    STORE SHARED_1
    LOADI 10
    STORE TIMER_L
WAIT_STUFF:
    LOAD TIMER_L
    JMPNZ WAIT_STUFF

NEXT_BIT:
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP
    JMP MAIN_LOOP
