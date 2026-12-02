// ==========================================
// Ethernet CPU 5: RX Deserializer & CRC Feeder (v2-sram-10core)
// Reads decoded bits from SHARED_2 (stalls automatically).
// Shifts LSB first into R2, feeds CRC_DATA (0xD) and TX_FIFO.
// ==========================================

START:
    LOADI 8            // 8 bits per byte
    STORE R3
    LOADI 0            // Byte accumulator
    STORE R2

BIT_LOOP:
    LOAD SHARED_2      // Stalls until bit arrives from CPU 4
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

    // Decrement counter
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ BIT_LOOP

    // Feed to hardware CRC Accelerator (0xD) and Host TX_FIFO
    LOAD R2
    STORE CRC_DATA
    LOAD R2
    STORE TX_FIFO

    JMP START
