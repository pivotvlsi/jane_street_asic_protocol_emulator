// ==========================================
// UART RX - Core 0 (The Sampler) (v2-sram-10core)
// Pin 1: RX Input
// SHARED_0 = full baud, SHARED_2 = half baud, SHARED_3 = bit counter
// ==========================================

BOOT:
    LOAD RX_FIFO       // Host supplies full baud delay
    STORE SHARED_0
    SHR
    STORE SHARED_2

START:
WAIT_START:
    LOADIB 2
    LOAD PIN_STATE
    AND
    JMPNZ WAIT_START   // If Pin 1 is HIGH (0x2), keep waiting

    // Wait half a baud period to sample center of start bit
    LOAD SHARED_2
    STORE SHARED_2
    STORE TIMER_L
    LOAD TIMER_L

    // Verify it's still LOW (noise filter)
    LOADIB 2
    LOAD PIN_STATE
    AND
    JMPNZ WAIT_START

    // Send 0xFF start token to Processor core on SHARED_1
    LOADI 0xFF
    STORE SHARED_1

    LOADI 8
    STORE SHARED_3     // 8 bits

BIT_LOOP:
    LOAD SHARED_0
    STORE SHARED_0
    STORE TIMER_L
    LOAD TIMER_L

    LOAD PIN_STATE
    STORE SHARED_1     // Send raw pins to Core 1

    // Decrement bit counter
    LOAD SHARED_3
    LOADIB 1
    SUB
    STORE SHARED_3
    JMPNZ BIT_LOOP

    // Wait for Stop Bit (full baud)
    LOAD SHARED_0
    STORE SHARED_0
    STORE TIMER_L
    LOAD TIMER_L

    // Verify Stop Bit is HIGH
    LOADIB 2
    LOAD PIN_STATE
    AND
    JMPNZ END_BYTE

    // FRAMING ERROR!
    LOADI 0xFF
    STORE TX_FIFO

END_BYTE:
    JMP START
