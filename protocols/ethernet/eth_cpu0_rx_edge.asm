// ==========================================
// Ethernet CPU 0: RX Edge Detector (Manchester) (v2-sram-10core)
// Syncs to data edges, skips clock edges using 3/4 T delay (SHARED_1).
// Pushes decoded bit levels to SHARED_0.
// ==========================================

    // Get 3/4 Bit Time Delay from Host
    LOAD RX_FIFO
    STORE SHARED_1

    // Initialize Old State
    LOAD PIN_STATE
    LOADIB 1           // Mask Pin 0
    AND
    STORE R2           // R2 = Old State

WAIT_EDGE:
    LOAD PIN_STATE
    LOADIB 1
    AND
    STORE R3

    STORE B
    LOAD R2
    SUB
    JMPNZ EDGE_FOUND
    JMP WAIT_EDGE

EDGE_FOUND:
    LOAD R3
    STORE R2

    LOAD R3
    STORE SHARED_0

    // Wait 3/4 Bit Time to skip potential clock edge
    LOAD SHARED_1
    STORE SHARED_1
    STORE TIMER_L
    LOAD TIMER_L

    // Update Old State after delay
    LOAD PIN_STATE
    LOADIB 1
    AND
    STORE R2

    JMP WAIT_EDGE
