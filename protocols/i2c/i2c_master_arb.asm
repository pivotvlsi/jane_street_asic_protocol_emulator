// ==========================================
// I2C Master with Arbitration Loss Detection (v2-sram-10core)
// Pin 0 (SDA) and Pin 1 (SCL)
// SHARED_0 = saved PIN_DIR (2 if '1' was sent, 3 otherwise)
// ==========================================

START_COND:
    SET0 0
    SET0 1

    // Start condition: SDA Low
    LOADI 1
    STORE PIN_DIR

    // Pull SCL Low
    LOADI 3
    STORE SHARED_0
    STORE PIN_DIR

WRITE_BYTE:
    LOAD RX_FIFO
    STORE R2
    LOADI 8
    STORE R3

BIT_LOOP:
    LOAD R2
    SHL
    STORE R2
    JMPC SEND_ONE

SEND_ZERO:
    LOADI 3
    STORE SHARED_0
    STORE PIN_DIR
    LOADI 1
    STORE PIN_DIR
    JMP WAIT_SCL

SEND_ONE:
    LOADI 2
    STORE SHARED_0     // 2 = indicates '1' was sent
    STORE PIN_DIR
    LOADI 0
    STORE PIN_DIR

WAIT_SCL:
    // If SHARED_0 == 2, check arbitration
    LOAD SHARED_0
    STORE SHARED_0
    LOADIB 2
    SUB
    JMPNZ PULL_SCL_LOW

    // Sent '1': sample SDA (PIN_STATE & 1)
    LOAD PIN_STATE
    LOADIB 1
    AND
    JMPNZ RESTORE_DIR

    // ARBITRATION LOST!
    LOADI 0
    STORE PIN_DIR
    LOADI 0xEE         // 0xEE = Arbitration Lost code
    STORE TX_FIFO
    JMP START_COND

RESTORE_DIR:
    LOADI 3
    STORE SHARED_0

PULL_SCL_LOW:
    LOAD SHARED_0
    STORE SHARED_0
    STORE PIN_DIR

    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

    JMP WRITE_BYTE
