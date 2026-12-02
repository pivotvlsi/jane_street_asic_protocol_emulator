// ==========================================
// I2C Slave TX (Transmit Byte) (v2-sram-10core)
// Emulates I2C Slave on Pin 0 (SDA) and Pin 1 (SCL)
// ==========================================

    LOADI 0
    STORE PIN_DIR

WRITE_BYTE:
    LOAD RX_FIFO
    STORE R2

    LOADI 8
    STORE R3

BIT_LOOP:
WAIT_SCL_LOW:
    LOAD PIN_STATE
    LOADIB 2
    AND
    JMPNZ WAIT_SCL_LOW

    // SCL is low. Drive SDA with MSB of R2.
    LOAD R2
    SHL
    STORE R2
    JMPC SEND_ONE

SEND_ZERO:
    LOADI 1            // Pin 0 Output (drives 0)
    STORE PIN_DIR
    JMP WAIT_SCL_HIGH

SEND_ONE:
    LOADI 0            // Release SDA (High-Z)
    STORE PIN_DIR

WAIT_SCL_HIGH:
    LOAD PIN_STATE
    LOADIB 2
    AND
    JMPNZ SCL_IS_HIGH
    JMP WAIT_SCL_HIGH

SCL_IS_HIGH:
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

WAIT_SCL_LOW_END:
    LOAD PIN_STATE
    LOADIB 2
    AND
    JMPNZ WAIT_SCL_LOW_END

    LOADI 0
    STORE PIN_DIR

    JMP WRITE_BYTE
