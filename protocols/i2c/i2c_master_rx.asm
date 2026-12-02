// ==========================================
// I2C Master RX (Read Byte) (v2-sram-10core)
// Pin 0 (SDA) and Pin 1 (SCL)
// ==========================================

    // Start with SCL Low, SDA High-Z
    LOADI 2            // SCL=Output(0), SDA=Input(Z)
    STORE PIN_DIR

READ_BYTE:
    LOAD RX_FIFO       // Block until Host triggers read
    LOADI 0
    STORE R2           // Accumulator for received byte
    LOADI 8
    STORE R3           // Bit counter

BIT_LOOP:
    // Release SCL (Both High-Z) -> SCL goes High
    LOADI 0
    STORE PIN_DIR

    // Wait for SCL HIGH (Pin 1 == 1) for clock stretching
    LOADI 255
    STORE TIMER_L
CLK_STRETCH:
    LOAD PIN_STATE
    LOADIB 2
    AND
    JMPNZ SCL_HIGH

    LOAD TIMER_L
    JMPNZ CLK_STRETCH

    // Timeout Error! Release bus and retry
    LOADI 0
    STORE PIN_DIR
    JMP READ_BYTE

SCL_HIGH:
    LOADI 24
    STORE TIMER_L
DELAY_HIGH:
    LOAD TIMER_L
    JMPNZ DELAY_HIGH

    // Shift Accumulator Left
    LOAD R2
    SHL
    STORE R2

    // Sample SDA (Pin 0)
    LOAD PIN_STATE
    LOADIB 1
    AND

    // Add sampled bit
    STORE B
    LOAD R2
    ADD
    STORE R2

    // Pull SCL Low again
    LOADI 2
    STORE PIN_DIR

    LOADI 48
    STORE TIMER_L
DELAY_LOW:
    LOAD TIMER_L
    JMPNZ DELAY_LOW

    // Loop mgmt
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

    // Push received byte to Host
    LOAD R2
    STORE TX_FIFO

    JMP READ_BYTE
