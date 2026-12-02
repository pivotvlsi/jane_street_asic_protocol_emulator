// ==========================================
// Ethernet CPU 3: TX Serializer (v2-sram-10core)
// Reads payload bytes from RX_FIFO and serializes LSB-first to SHARED_0.
// ==========================================

START:
    LOAD RX_FIFO       // Block until byte arrives from Host
    STORE R2
    LOADI 8
    STORE R3           // Bit counter

BIT_LOOP:
    // Extract LSB and push to CPU 2 on SHARED_0
    LOAD R2
    LOADIB 1
    AND
    STORE SHARED_0

    // Shift data right
    LOAD R2
    SHR
    STORE R2

    // Decrement counter
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP
    JMP START
