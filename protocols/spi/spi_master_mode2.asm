// ==========================================
// SPI Master (Mode 2: CPOL=1, CPHA=0)
// Pin 0 (CS_N), Pin 1 (SCK idle HIGH), Pin 2 (MOSI), Pin 3 (MISO)
// CPHA=0: Setup MOSI while SCK=1, sample MISO on leading (falling) edge
// ==========================================

INIT:
    LOADI 7
    STORE PIN_DIR
    SET1 0             // CS_N = 1
    SET1 1             // SCK  = 1 (CPOL=1)
    SET0 2             // MOSI = 0
    LOADI 1
    STORE R7

MAIN_LOOP:
    LOAD RX_FIFO
    STORE R2
    SET0 0             // CS_N = 0
    LOADI 8
    STORE R3
    LOADI 0
    STORE R4

BIT_LOOP:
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

    // Leading edge (falling): SCK = 0, sample MISO
    SET0 1
    LOAD R4
    SHL
    STORE R4
    LOAD PIN_STATE
    LOADIB 8
    AND
    JMPNZ SAMPLE_ONE
    JMP CLK_LOW_WAIT

SAMPLE_ONE:
    LOAD R7
    STORE B
    LOAD R4
    ADD
    STORE R4

CLK_LOW_WAIT:
    LOADI 4
    STORE TIMER_L
WAIT_L:
    LOAD TIMER_L
    JMPNZ WAIT_L

    // Trailing edge (rising): SCK = 1
    SET1 1
    LOAD R7
    STORE B
    LOAD R3
    SUB
    STORE R3
    JMPNZ BIT_LOOP

TRANSFER_DONE:
    SET1 0             // CS_N = 1
    LOAD R4
    STORE TX_FIFO
    JMP MAIN_LOOP
