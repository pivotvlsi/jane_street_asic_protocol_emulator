// ==========================================
// UART Transmitter (8N1) (v2-sram-10core)
// Emulates a standard UART TX on Pin 0
// SHARED_0 stores persistent baud delay (re-armed on each load)
// ==========================================

BOOT:
    SET1 0             // Initialize UART TX to IDLE HIGH
    LOADI 1
    STORE PIN_DIR      // Set Pin 0 to Output

    LOAD RX_FIFO       // Wait for Host to send Baud Rate config
    STORE SHARED_0

START:
    LOAD RX_FIFO       // Block until Host sends data
    STORE R2           // R2 = Data

    SET0 0             // Start bit (LOW)
    LOAD SHARED_0
    STORE SHARED_0     // Re-arm valid bit
    STORE TIMER_L
WAIT_START_BIT:
    LOAD TIMER_L
    JMPNZ WAIT_START_BIT

    LOADI 8
    STORE R3           // R3 = Bit counter (8)

BIT_LOOP:
    LOAD R2
    SHR                // LSB -> Carry Flag
    STORE R2
    JMPC SEND_ONE

SEND_ZERO:
    SET0 0
    JMP WAIT_BIT

SEND_ONE:
    SET1 0

WAIT_BIT:
    LOAD SHARED_0
    STORE SHARED_0
    STORE TIMER_L
WAIT_DATA_BIT:
    LOAD TIMER_L
    JMPNZ WAIT_DATA_BIT

    // Decrement Bit Counter
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

    // Stop Bit
    SET1 0
    LOAD SHARED_0
    STORE SHARED_0
    STORE TIMER_L
WAIT_STOP_BIT:
    LOAD TIMER_L
    JMPNZ WAIT_STOP_BIT

    JMP START
