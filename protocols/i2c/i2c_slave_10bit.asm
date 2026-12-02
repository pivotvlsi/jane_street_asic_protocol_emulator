// ==========================================
// I2C 10-bit Slave Receive (v2-sram-10core)
// Pin 0 (SDA) and Pin 1 (SCL)
// SHARED_0 = byte counter (Header, AddrLow, Payload Data)
// ==========================================

START:
    LOADI 0
    STORE PIN_DIR      // High-Z

WAIT_START:
    // Wait for SCL=1, SDA=0 (Binary 2)
    LOAD PIN_STATE
    LOADIB 3
    AND
    LOADIB 2
    SUB
    JMPNZ WAIT_START

    // Set byte counter = 3
    LOADI 3
    STORE SHARED_0

READ_BYTE:
    LOADI 8
    STORE R3           // Bit counter
    LOADI 0
    STORE R2           // Accumulator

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

    // Read SDA
    LOAD PIN_STATE
    LOADIB 1
    AND
    STORE B

    LOAD R2
    ADD
    STORE R2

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
    JMPNZ READ_BYTE

    // All 3 bytes read, R2 holds the payload data byte
    LOAD R2
    STORE TX_FIFO

    JMP START
