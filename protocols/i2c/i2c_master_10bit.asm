// ==========================================
// I2C 10-bit Master (v2-sram-10core)
// Pin 0 (SDA) and Pin 1 (SCL)
// SHARED_0 = remaining byte counter (3: Header, AddrLow, Data)
// ==========================================

START_COND:
    SET0 0
    SET0 1

    // SDA Output 0, SCL High-Z -> Start Condition
    LOADI 1
    STORE PIN_DIR

    LOADI 60
    STORE TIMER_L
START_DELAY:
    LOAD TIMER_L
    JMPNZ START_DELAY

    // Pull SCL Low
    LOADI 3
    STORE PIN_DIR

    // Transmit 3 bytes: Header, AddrLow, Data
    LOADI 3
    STORE SHARED_0

NEXT_BYTE:
    LOAD RX_FIFO
    STORE R2
    LOADI 8
    STORE R3

BIT_LOOP:
    LOADI 48
    STORE TIMER_L
DELAY_LOW:
    LOAD TIMER_L
    JMPNZ DELAY_LOW

    LOAD R2
    SHL
    STORE R2
    JMPC SEND_ONE

SEND_ZERO:
    LOADI 3
    STORE PIN_DIR
    LOADI 1
    STORE PIN_DIR
    JMP WAIT_SCL_HIGH

SEND_ONE:
    LOADI 2
    STORE PIN_DIR
    LOADI 0
    STORE PIN_DIR

WAIT_SCL_HIGH:
    LOADI 24
    STORE TIMER_L
DELAY_HIGH:
    LOAD TIMER_L
    JMPNZ DELAY_HIGH

    // Pull SCL Low
    LOADI 3
    STORE PIN_DIR

    // Decrement bit counter
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

    // Decrement byte counter
    LOAD SHARED_0
    LOADIB 1
    SUB
    STORE SHARED_0
    JMPNZ NEXT_BYTE

    JMP START_COND
