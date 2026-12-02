// ==========================================
// I2C Slave (Receive Byte) (v2-sram-10core)
// Emulates I2C Slave on Pin 0 (SDA) and Pin 1 (SCL)
// ==========================================

START:
    LOADI 0
    STORE PIN_DIR      // Set both pins to Input (High-Z)

WAIT_START:
    // Wait for SCL=1, SDA=0 (Binary 2)
    LOAD PIN_STATE
    LOADIB 3
    AND
    LOADIB 2
    SUB
    JMPNZ WAIT_START

READ_BYTE:
    LOADI 8
    STORE R3           // Bit counter
    LOADI 0
    STORE R2           // Byte accumulator

BIT_LOOP:
WAIT_SCL_LOW:
    LOAD PIN_STATE
    LOADIB 2
    AND
    JMPNZ WAIT_SCL_LOW

WAIT_SCL_HIGH:
    LOAD PIN_STATE
    LOADIB 2
    AND
    JMPNZ SCL_IS_HIGH
    JMP WAIT_SCL_HIGH

SCL_IS_HIGH:
    LOAD R2
    SHL
    STORE R2

    // Read SDA (Pin 0)
    LOAD PIN_STATE
    LOADIB 1
    AND
    STORE B

    LOAD R2
    ADD
    STORE R2

    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

    LOAD R2
    STORE TX_FIFO

    JMP START
