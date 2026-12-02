// ==========================================
// UART RX Parity Watchdog (v2-sram-10core)
// Reads the received byte from SHARED_0
// Calculates 8-bit even parity and pushes 0x00 (OK) or 0xFF (Err) to TX_FIFO
// ==========================================

BOOT:
    LOAD SHARED_0
    STORE R2           // R2 = Data byte

    LOADI 0
    STORE R3           // R3 = Parity sum

    LOADI 8
    STORE SHARED_1     // Loop counter

PARITY_LOOP:
    LOAD R2
    LOADIB 1
    AND                // ACC = R2 & 1

    STORE B
    LOAD R3
    XOR                // ACC = R3 ^ (R2 & 1)
    STORE R3

    LOAD R2
    SHR
    STORE R2

    LOAD SHARED_1
    LOADIB 1
    SUB
    STORE SHARED_1
    JMPNZ PARITY_LOOP

    LOAD R3
    JMPNZ PARITY_ERROR

    LOADI 0
    STORE TX_FIFO
    JMP BOOT

PARITY_ERROR:
    LOADI 0xFF
    STORE TX_FIFO
    JMP BOOT
