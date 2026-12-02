// ==========================================
// I2C Master (Start & Write Byte) (v2-sram-10core)
// Emulates Open-Drain I2C on Pin 0 (SDA) and Pin 1 (SCL)
// SHARED_0 saves current SCL-low PIN_DIR state (3=SDA low, 2=SDA high-Z)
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

    // SDA Output 0, SCL Output 0 -> SCL goes Low
    LOADI 3
    STORE SHARED_0
    STORE PIN_DIR

WRITE_BYTE:
    LOAD RX_FIFO
    STORE R2

    LOADI 8
    STORE R3           // Bit counter

BIT_LOOP:
    LOADI 48
    STORE TIMER_L
DELAY_LOW:
    LOAD TIMER_L
    JMPNZ DELAY_LOW

    LOAD R2
    SHL                // MSB -> Carry
    STORE R2
    JMPC SEND_ONE

SEND_ZERO:
    // Drive SDA Low (SCL=0, SDA=0 => PIN_DIR=3)
    LOADI 3
    STORE SHARED_0
    STORE PIN_DIR
    // Release SCL (SCL Input, SDA Output => PIN_DIR=1)
    LOADI 1
    STORE PIN_DIR
    JMP WAIT_SCL_HIGH

SEND_ONE:
    // Release SDA (SCL Output, SDA Input => PIN_DIR=2)
    LOADI 2
    STORE SHARED_0
    STORE PIN_DIR
    // Release SCL (Both High-Z => PIN_DIR=0)
    LOADI 0
    STORE PIN_DIR

WAIT_SCL_HIGH:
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
    JMP WRITE_BYTE

SCL_HIGH:
    LOADI 24
    STORE TIMER_L
DELAY_HIGH:
    LOAD TIMER_L
    JMPNZ DELAY_HIGH

    // Pull SCL Low again preserving SDA direction
    LOAD SHARED_0
    STORE SHARED_0
    STORE PIN_DIR

    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

    JMP WRITE_BYTE
