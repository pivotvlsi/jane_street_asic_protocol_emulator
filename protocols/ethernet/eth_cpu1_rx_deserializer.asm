// ==========================================
// Ethernet CPU 1: RX Deserializer (v2-sram-10core)
// Reads decoded bits from SHARED_0 (stalls automatically).
// Shifts LSB first into R2 and pushes completed byte to TX_FIFO.
// ==========================================

START:
    LOADI 8            // 8 bits per byte
    STORE R3
    LOADI 0            // Byte accumulator
    STORE R2

BIT_LOOP:
    LOAD SHARED_0      // Stalls until bit arrives from CPU 0
    JMPNZ SET_MSB
    LOADI 0
    JMP ADD_TO_ACC

SET_MSB:
    LOADI 128          // 0x80 (MSB set)

ADD_TO_ACC:
    STORE B
    LOAD R2
    SHR
    ADD
    STORE R2

    // Decrement Counter
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

    // Byte complete: push to Host!
    LOAD R2
    STORE TX_FIFO

    JMP START
