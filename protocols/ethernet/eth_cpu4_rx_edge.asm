// ==========================================
// Ethernet CPU 4: RX Edge Detector (Manchester) (v2-sram-10core)
// Syncs to mid-bit data edges on Pin 2 (UIO[2]), skips clock edges via 3/4 T delay (SHARED_0).
// Pushes decoded bits (0 or 1) to SHARED_2 for CPU 5.
// ==========================================

    // Get 3/4 Bit Time Delay from Host RX_FIFO
    LOAD RX_FIFO
    STORE SHARED_0

    // Initialize Old State on Pin 2 (mask 0x04)
    LOAD PIN_STATE
    LOADIB 4
    AND
    STORE R2           // R2 = Old State

WAIT_EDGE:
    LOAD PIN_STATE
    LOADIB 4
    AND
    STORE R3           // R3 = New sampled state

    STORE B
    LOAD R2
    SUB
    JMPNZ EDGE_FOUND
    JMP WAIT_EDGE

EDGE_FOUND:
    LOAD R3
    STORE R2

    LOAD R3
    JMPNZ PUSH_ONE

PUSH_ZERO:
    LOADI 0
    STORE SHARED_2
    JMP SKIP_DELAY

PUSH_ONE:
    LOADI 1
    STORE SHARED_2

SKIP_DELAY:
    // Wait 3/4 Bit Time to skip clock edge
    LOAD SHARED_0
    STORE SHARED_0
    STORE TIMER_L
    LOAD TIMER_L

    // Update Old State after delay
    LOAD PIN_STATE
    LOADIB 4
    AND
    STORE R2

    JMP WAIT_EDGE
