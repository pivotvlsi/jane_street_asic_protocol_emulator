// ==========================================
// CAN 2.0A/B RX Sampler & CRC-15 Feeder
// Pin 1 (CAN_RX): Detects SOF (1->0), samples bits, feeds CRC_DATA (0xD)
// ==========================================

INIT:
    LOADI 0
    STORE PIN_DIR
    LOADI 1
    STORE R7

WAIT_SOF:
    LOAD PIN_STATE
    LOADIB 2           // Mask Pin 1
    AND
    JMPNZ WAIT_SOF     // Wait for dominant 0

    // Align to first data bit center
    LOADI 12
    STORE TIMER_L
SOF_ALIGN:
    LOAD TIMER_L
    JMPNZ SOF_ALIGN

    LOADI 8
    STORE R3
    LOADI 0
    STORE R2

SAMPLE_BIT:
    LOAD R2
    SHL
    STORE R2
    LOAD PIN_STATE
    LOADIB 2
    AND
    JMPNZ BIT_ONE
    JMP BIT_DELAY
BIT_ONE:
    LOAD R7
    STORE B
    LOAD R2
    ADD
    STORE R2

BIT_DELAY:
    LOADI 10
    STORE TIMER_L
WAIT_S:
    LOAD TIMER_L
    JMPNZ WAIT_S

    LOAD R7
    STORE B
    LOAD R3
    SUB
    STORE R3
    JMPNZ SAMPLE_BIT

    LOAD R2
    STORE CRC_DATA
    LOAD R2
    STORE TX_FIFO
    JMP WAIT_SOF
