// ==========================================
// SPI Master (Mode 3: CPOL=1, CPHA=1) (v2-sram-10core)
// Pin 0 (CS_N), Pin 1 (SCK idle HIGH), Pin 2 (MOSI), Pin 3 (MISO)
// CPHA=1: Shift MOSI on leading (falling) edge, sample MISO on trailing (rising) edge
// ==========================================

INIT:
    LOADI 7
    STORE PIN_DIR
    SET1 0             // CS_N = 1
    SET1 1             // SCK  = 1 (CPOL=1)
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
    SET0 1             // Leading edge (falling): SCK = 0
    LOAD R2
    SHL
    STORE R2
    JMPC DRIVE_ONE

DRIVE_ZERO:
    SET0 2
    JMP CLK_LOW_WAIT

DRIVE_ONE:
    SET1 2

CLK_LOW_WAIT:
    LOADI 4
    STORE TIMER_L
WAIT_L:
    LOAD TIMER_L
    JMPNZ WAIT_L

    SET1 1             // Trailing edge (rising): SCK = 1, sample MISO
    LOAD SHARED_0
    SHL
    STORE SHARED_0
    LOAD PIN_STATE
    LOADIB 8
    AND
    JMPNZ SAMPLE_ONE
    JMP CLK_HIGH_WAIT

SAMPLE_ONE:
    LOAD SHARED_0
    LOADIB 1
    ADD
    STORE SHARED_0

CLK_HIGH_WAIT:
    LOADI 4
    STORE TIMER_L
WAIT_H:
    LOAD TIMER_L
    JMPNZ WAIT_H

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
