// ==========================================
// ARM SWD (Serial Wire Debug) Master (v2-sram-10core)
// Pin 0 (SWCLK) - Output, Pin 1 (SWDIO) - Bidirectional
// Host sends 8-bit SWD Request Header via RX_FIFO (LSB first),
// core clocks turnaround + 3-bit ACK back to TX_FIFO.
// ==========================================

INIT:
    LOADI 3            // Pin 0=Out, Pin 1=Out
    STORE PIN_DIR
    SET0 0             // SWCLK = 0
    SET0 1             // SWDIO = 0

MAIN_LOOP:
    LOAD RX_FIFO       // Get 8-bit SWD header byte
    STORE R2
    LOADI 3            // SWDIO = Output
    STORE PIN_DIR
    LOADI 8
    STORE R3

TX_BIT:
    LOAD R2
    SHR                // LSB into Carry
    STORE R2
    JMPC TX_ONE
    SET0 1
    JMP TX_CLK
TX_ONE:
    SET1 1
TX_CLK:
    SET1 0             // SWCLK rising
    NOP
    SET0 0             // SWCLK falling
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ TX_BIT

    // Turnaround cycle (SWDIO = Input)
    LOADI 1            // Pin 0=Out, Pin 1=In
    STORE PIN_DIR
    SET1 0
    NOP
    SET0 0

    // Sample 3-bit ACK (LSB first into SHARED_0)
    LOADI 3
    STORE R3
    LOADI 0
    STORE SHARED_0
ACK_BIT:
    SET1 0             // SWCLK rising
    LOAD SHARED_0
    SHR
    STORE SHARED_0
    LOAD PIN_STATE
    LOADIB 2           // Mask Pin 1
    AND
    JMPNZ ACK_ONE
    JMP ACK_NEXT
ACK_ONE:
    LOAD SHARED_0
    LOADIB 4           // Set bit 2 of 3-bit ACK
    ADD
    STORE SHARED_0
ACK_NEXT:
    SET0 0             // SWCLK falling
    LOAD R3
    LOADIB 1
    SUB
    STORE R3
    JMPNZ ACK_BIT

    LOAD SHARED_0
    STORE TX_FIFO      // Return 3-bit ACK to host
    JMP MAIN_LOOP
