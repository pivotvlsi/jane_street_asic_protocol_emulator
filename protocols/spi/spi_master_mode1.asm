// ==========================================
// SPI Master (Mode 1: CPOL=0, CPHA=1) (v2-sram-10core)
// Pin 0 (CS_N), Pin 1 (SCK idle LOW), Pin 2 (MOSI), Pin 3 (MISO)
// CPHA=1: Shift MOSI on leading (rising) edge, sample MISO on trailing (falling) edge
// ==========================================

INIT:
    LOADI 7
    STORE PIN_DIR
    SET1 0             // CS_N = 1
    SET0 1             // SCK  = 0 (CPOL=0)
    SET0 2             // MOSI = 0

MAIN_LOOP:
    LOAD RX_FIFO
    STORE R2
    SET0 0             // CS_N = 0
    LOADI 8
    STORE R3
    LOADI 0
    STORE SHARED_0

BIT_LOOP:
    SET1 1             // Leading edge (rising): SCK = 1
    LOAD R2
    SHL
    STORE R2
    JMPC DRIVE_ONE

DRIVE_ZERO:
    SET0 2
    JMP CLK_HIGH_WAIT

DRIVE_ONE:
    SET1 2

CLK_HIGH_WAIT:
    LOADI 4
    STORE TIMER_L
WAIT_H:
    LOAD TIMER_L
    JMPNZ WAIT_H

    SET0 1             // Trailing edge (falling): SCK = 0
    LOAD SHARED_0
    SHL
    STORE SHARED_0
    LOAD PIN_STATE
    LOADIB 8
    AND
    JMPNZ SAMPLE_ONE
    JMP CLK_LOW_WAIT

SAMPLE_ONE:
    LOAD SHARED_0
    LOADIB 1
    ADD
    STORE SHARED_0

CLK_LOW_WAIT:
    LOADI 4
    STORE TIMER_L
WAIT_L:
    LOAD TIMER_L
    JMPNZ WAIT_L

    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

TRANSFER_DONE:
    SET1 0             // CS_N = 1
    LOAD SHARED_0
    STORE TX_FIFO
    JMP MAIN_LOOP
