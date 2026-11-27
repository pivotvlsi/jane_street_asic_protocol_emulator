// ==========================================
// CAN 2.0A/B TX Driver with 5-Bit Stuffing
// Pin 0 (CAN_TX): 0 = Dominant, 1 = Recessive (idle)
// ==========================================

INIT:
    LOADI 1            // Pin 0=Out, Pin 1=In
    STORE PIN_DIR
    STORE R7           // R7 = 1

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
    STORE R4           // Last bit polarity (0)
    STORE R5           // Consecutive identical count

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
    LOAD R4
    XOR
    JMPNZ RESET_CNT
    LOAD R7
    STORE B
    LOAD R5
    ADD
    STORE R5
    JMP BIT_WAIT
RESET_CNT:
    LOAD B             // Restore current bit from B
    STORE R4
    LOAD R7
    STORE R5

BIT_WAIT:
    LOADI 10
    STORE TIMER_L
WAIT_B:
    LOAD TIMER_L
    JMPNZ WAIT_B

    // Check if R5 == 5 -> insert stuffed opposite bit
    LOADI 5
    STORE B
    LOAD R5
    SUB
    JMPNZ NEXT_BIT

    LOAD R4
    JMPNZ STUFF_ZERO
    SET1 0
    LOADI 1
    JMP STUFF_DONE
STUFF_ZERO:
    SET0 0
    LOADI 0
STUFF_DONE:
    STORE R4
    LOAD R7
    STORE R5
    LOADI 10
    STORE TIMER_L
WAIT_STUFF:
    LOAD TIMER_L
    JMPNZ WAIT_STUFF

NEXT_BIT:
    LOAD R7
    STORE B
    LOAD R3
    SUB
    STORE R3
    JMPNZ BIT_LOOP
    JMP MAIN_LOOP
