// ==========================================
// SPI Master (Mode 0: CPOL=0, CPHA=0) (v2-sram-10core)
// Pin 0 (CS_N), Pin 1 (SCK idle LOW), Pin 2 (MOSI), Pin 3 (MISO)
// ==========================================

INIT:
    LOADI 7            // Pin 0, 1, 2 = Output (1), Pin 3 = Input (0)
    STORE PIN_DIR
    SET1 0             // CS_N = 1 (Idle high)
    SET0 1             // SCK  = 0 (Mode 0: idle low)
    SET0 2             // MOSI = 0

MAIN_LOOP:
    LOAD RX_FIFO
    STORE R2           // R2 = TX data byte
    SET0 0             // Assert CS_N low
    LOADI 8
    STORE R3           // Bit counter
    LOADI 0
    STORE SHARED_0     // RX shift register

BIT_LOOP:
    LOAD R2
    SHL
    STORE R2
    JMPC DRIVE_ONE

DRIVE_ZERO:
    SET0 2
    JMP SCK_HIGH

DRIVE_ONE:
    SET1 2

SCK_HIGH:
    LOADI 4
    STORE TIMER_L
WAIT_CLK_LOW:
    LOAD TIMER_L
    JMPNZ WAIT_CLK_LOW

    SET1 1             // Rising edge: SCK = 1

    LOAD SHARED_0
    SHL
    STORE SHARED_0

    LOAD PIN_STATE
    LOADIB 8           // Mask Pin 3 (MISO)
    AND
    JMPNZ SAMPLE_ONE
    JMP SAMPLE_DONE

SAMPLE_ONE:
    LOAD SHARED_0
    LOADIB 1
    ADD
    STORE SHARED_0

SAMPLE_DONE:
    LOADI 4
    STORE TIMER_L
WAIT_CLK_HIGH:
    LOAD TIMER_L
    JMPNZ WAIT_CLK_HIGH

    SET0 1             // Falling edge: SCK = 0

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
