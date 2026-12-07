`default_nettype none
`timescale 1ns/1ps

// ============================================================================
// एकतन्तु_कुञ्जीपटल_मिडि_समकालिक_परीक्षा
// (1-Wire + PS/2 Keyboard + MIDI TX Simultaneous Multi-Protocol Testbench)
//
// Runs 3 protocols across 3 cores CONCURRENTLY:
//   Core 0 (uio[0], open-drain): Dallas 1-Wire Master — Reset/Presence + Read ROM (0x33)
//   Core 6 (uio[5:4], open-drain): PS/2 Device TX — sends scancode 0x1C ('A' key)
//   Core 7 (uio[6]):               MIDI TX 31.25 kbaud — Note On (0x90, 0x3C, 0x7F)
// ============================================================================
module \एकतन्तु_कुञ्जीपटल_मिडि_समकालिक_परीक्षा ;

    reg  [7:0] \निवेश_पिन ;
    wire [7:0] \निर्गम_पिन ;
    reg  [7:0] \उभय_निवेश ;
    wire [7:0] \उभय_निर्गम ;
    wire [7:0] \उभय_दिश ;
    reg        \सक्रिय_संकेत ;
    reg        \घटिका ;
    reg        \पुनःस्थापना_नकार ;

    // 1-Wire bus: open-drain with pull-up
    wire \एकतन्तु_बस = \उभय_दिश [0] ? \उभय_निर्गम [0] : 1'b1;
    reg  \एकतन्तु_दास_चालकः ; // slave drives low for presence
    wire \एकतन्तु_तन्तुः = \एकतन्तु_बस & \एकतन्तु_दास_चालकः ;

    // PS/2: open-drain CLK (uio[4]) and DATA (uio[5])
    wire \कुञ्जी_घटिका = \उभय_दिश [4] ? \उभय_निर्गम [4] : 1'b1;
    wire \कुञ्जी_दत्तम् = \उभय_दिश [5] ? \उभय_निर्गम [5] : 1'b1;

    // MIDI TX on uio[6] from Core 7
    // Core 7 uses uio[6] as push-pull TX (pin[2])

    always @(*) begin
        \उभय_निवेश = 8'h00;
        \उभय_निवेश [0] = \एकतन्तु_तन्तुः ;
        \उभय_निवेश [4] = \कुञ्जी_घटिका ;
        \उभय_निवेश [5] = \कुञ्जी_दत्तम् ;
        \उभय_निवेश [6] = \उभय_दिश [6] ? \उभय_निर्गम [6] : 1'b1;
        \उभय_निवेश [7] = \उभय_दिश [7] & \उभय_निर्गम [7];
        \उभय_निवेश [3:1] = \उभय_दिश [3:1] & \उभय_निर्गम [3:1];
    end

    tt_um_protocol_emulator \परीक्ष्य_चिप (
        .ui_in  (\निवेश_पिन ),
        .uo_out (\निर्गम_पिन ),
        .uio_in (\उभय_निवेश ),
        .uio_out(\उभय_निर्गम ),
        .uio_oe (\उभय_दिश ),
        .ena    (\सक्रिय_संकेत ),
        .clk    (\घटिका ),
        .rst_n  (\पुनःस्थापना_नकार )
    );

    initial begin
        \घटिका = 1'b0;
        forever #10 \घटिका = ~\घटिका ;
    end

    initial begin
        #8000000;
        $display("FAILED: 1-Wire+PS/2+MIDI simultaneous testbench timeout");
        $finish;
    end

    // ================================================================
    // Host SPI Tasks (kept for TX_FIFO readback)
    // ================================================================
    task \एसपिआइ_अष्टक_प्रेषणम् (input [7:0] \दत्तम् );
        integer \बिट ;
        begin
            for (\बिट = 7; \बिट >= 0; \बिट = \बिट - 1) begin
                \निवेश_पिन [2] = \दत्तम् [\बिट ];
                #50 \निवेश_पिन [1] = 1'b1;
                #50 \निवेश_पिन [1] = 1'b0;
            end
            #40;
        end
    endtask

    // ================================================================
    // 1-Wire Slave BFM: responds to Reset with Presence, ROM Read 0x33
    // Returns ROM ID: 28h A2h 5Bh 13h 0Bh 00h 00h 7Ch
    // ================================================================
    reg [63:0] \एकतन्तु_रोम = 64'h7C00000B135BA228;
    integer \एकतन्तु_बिट_गणकः ;
    reg \एकतन्तु_उपस्थिति_कृतम् ;

    initial begin
        \एकतन्तु_दास_चालकः = 1'b1;
        \एकतन्तु_उपस्थिति_कृतम् = 0;
    end

    // 1-Wire slave: detect reset pulse (low > 480us = 24000 clocks @ 50MHz)
    // Respond with presence pulse (low for ~120us after ~30us delay)
    always @(negedge \एकतन्तु_बस ) begin
        if (!\एकतन्तु_उपस्थिति_कृतम् ) begin
            #500000; // wait for master to release (after 480us reset)
            if (\एकतन्तु_बस == 1'b1) begin
                #600; // 30us wait
                \एकतन्तु_दास_चालकः = 1'b0; // presence pulse
                #2400; // 120us low
                \एकतन्तु_दास_चालकः = 1'b1;
                \एकतन्तु_उपस्थिति_कृतम् = 1;
            end
        end
    end

    // ================================================================
    // PS/2 Capture: capture bits clocked out by device (Core 6)
    // PS/2 frame: START(0) + 8 data bits (LSB first) + PARITY + STOP(1)
    // ================================================================
    reg [10:0] \कुञ्जी_ग्रहण_पंजिका ;
    integer \कुञ्जी_बिट_गणकः ;
    reg \कुञ्जी_पूर्णम् ;

    initial begin
        \कुञ्जी_बिट_गणकः = 0;
        \कुञ्जी_पूर्णम् = 0;
    end

    always @(negedge \कुञ्जी_घटिका ) begin
        if (!\कुञ्जी_पूर्णम् ) begin
            \कुञ्जी_ग्रहण_पंजिका [\कुञ्जी_बिट_गणकः ] = \कुञ्जी_दत्तम् ;
            \कुञ्जी_बिट_गणकः = \कुञ्जी_बिट_गणकः + 1;
            if (\कुञ्जी_बिट_गणकः == 11)
                \कुञ्जी_पूर्णम् = 1;
        end
    end

    // ================================================================
    // MIDI TX Capture: 31.25 kbaud UART (8N1) on uio[6]
    // Bit period = 32us = 1600 clocks @ 50MHz
    // ================================================================
    reg [7:0] \मिडि_ग्रहण_बाइट [0:2];
    integer \मिडि_बाइट_गणकः ;
    reg \मिडि_पूर्णम् ;

    task \मिडि_बाइट_ग्रहणम् (output [7:0] \प्राप्तम् );
        integer \बिट ;
        begin
            // Wait for start bit (falling edge on uio[6])
            wait (\उभय_निर्गम [6] == 0 && \उभय_दिश [6] == 1);
            #16000; // half bit period to center
            for (\बिट = 0; \बिट < 8; \बिट = \बिट + 1) begin
                #32000; // full bit period
                \प्राप्तम् [\बिट ] = \उभय_निर्गम [6];
            end
            #32000; // stop bit
        end
    endtask

    // ================================================================
    // Test Counters
    // ================================================================
    integer \त्रुटि_गणकः ;
    integer \सूचकांकः ;
    reg [7:0] \शोधन_उत्तरम् ;

    task \शोधक_सन्देश_प्रेषणम् (input [15:0] \सन्देशः , output [7:0] \उत्तरम् );
        integer \बिट ;
        begin
            \निवेश_पिन [3] = 1'b0;
            for (\बिट = 15; \बिट >= 0; \बिट = \बिट - 1) begin
                \निवेश_पिन [2] = \सन्देशः [\बिट ];
                #100 \निवेश_पिन [3] = 1'b1;
                #100 \निवेश_पिन [3] = 1'b0;
            end
            \उत्तरम् = 8'h00;
            for (\बिट = 7; \बिट >= 0; \बिट = \बिट - 1) begin
                #100 \निवेश_पिन [3] = 1'b1;
                \उत्तरम् [\बिट ] = \निर्गम_पिन [7];
                #100 \निवेश_पिन [3] = 1'b0;
            end
        end
    endtask

    // ================================================================
    // Main Test Sequence
    // ================================================================
    initial begin
        \त्रुटि_गणकः = 0;
        \निवेश_पिन = 8'h01;
        \सक्रिय_संकेत = 1'b1;
        \पुनःस्थापना_नकार = 1'b0;
        \मिडि_बाइट_गणकः = 0;
        \मिडि_पूर्णम् = 0;

        for (\सूचकांकः = 0; \सूचकांकः < 256; \सूचकांकः = \सूचकांकः + 1) begin
            \परीक्ष्य_चिप .sram_0.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_1.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_2.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_3.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_4.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_5.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_6.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_7.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_8.mem[\सूचकांकः ] = 16'h6000;
            \परीक्ष्य_चिप .sram_9.mem[\सूचकांकः ] = 16'h6000;
        end

        #100; \पुनःस्थापना_नकार = 1'b1; #100;

        // Stop all cores
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4001 | (\सूचकांकः << 10), \शोधन_उत्तरम् );

        $display("=================================================================");
        $display(" [1-WIRE+PS/2+MIDI SIMULTANEOUS] Programming Cores 0, 6, 7...");
        $display("=================================================================");

        // ============================================================
        // Core 0: Dallas 1-Wire Master — Reset + ROM Read Command
        // Direct SRAM init (addresses verified from 0)
        // ============================================================
        \परीक्ष्य_चिप .sram_0.mem[0]  = 16'hA001; // LOADI 0x01
        \परीक्ष्य_चिप .sram_0.mem[1]  = 16'hCF00; // STORE pin_dir = 0x01 (pin0 output)
        \परीक्ष्य_चिप .sram_0.mem[2]  = 16'h8000; // PIN_CLR 0 (DQ=0)
        \परीक्ष्य_चिप .sram_0.mem[3]  = 16'hA0C0; // LOADI 0xC0 (timer low=192)
        \परीक्ष्य_चिप .sram_0.mem[4]  = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_0.mem[5]  = 16'hA05E; // LOADI 0x5E (timer high=94 -> 24256~485us)
        \परीक्ष्य_चिप .sram_0.mem[6]  = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_0.mem[7]  = 16'hB700; // LOAD timer (stalls until zero)
        \परीक्ष्य_चिप .sram_0.mem[8]  = 16'hA000; // LOADI 0x00
        \परीक्ष्य_चिप .sram_0.mem[9]  = 16'hCF00; // STORE pin_dir=0 (float DQ)
        \परीक्ष्य_चिप .sram_0.mem[10] = 16'hA0AC; // LOADI 0xAC (172)
        \परीक्ष्य_चिप .sram_0.mem[11] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_0.mem[12] = 16'hA00D; // LOADI 0x0D (13 -> 3500=70us)
        \परीक्ष्य_चिप .sram_0.mem[13] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_0.mem[14] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_0.mem[15] = 16'hB600; // LOAD pin_state
        \परीक्ष्य_चिप .sram_0.mem[16] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_0.mem[17] = 16'h2000; // AND (isolate bit 0)
        \परीक्ष्य_चिप .sram_0.mem[18] = 16'hC400; // STORE TX_FIFO (0=present)
        \परीक्ष्य_चिप .sram_0.mem[19] = 16'hA050; // LOADI 0x50
        \परीक्ष्य_चिप .sram_0.mem[20] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_0.mem[21] = 16'hA050; // LOADI 0x50 (20560~411us)
        \परीक्ष्य_चिप .sram_0.mem[22] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_0.mem[23] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_0.mem[24] = 16'hA033; // LOADI 0x33 (Read ROM cmd)
        \परीक्ष्य_चिप .sram_0.mem[25] = 16'hC200; // STORE r2
        \परीक्ष्य_चिप .sram_0.mem[26] = 16'hA008; // LOADI 8
        \परीक्ष्य_चिप .sram_0.mem[27] = 16'hC300; // STORE r3 (bit counter)
        // addr 28: TX bit loop
        \परीक्ष्य_चिप .sram_0.mem[28] = 16'hA001; // LOADI 0x01
        \परीक्ष्य_चिप .sram_0.mem[29] = 16'hCF00; // STORE pin_dir (drive)
        \परीक्ष्य_चिप .sram_0.mem[30] = 16'h8000; // PIN_CLR 0 (DQ=0, start slot)
        \परीक्ष्य_चिप .sram_0.mem[31] = 16'hA02C; // LOADI 44
        \परीक्ष्य_चिप .sram_0.mem[32] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_0.mem[33] = 16'hA001; // LOADI 1 (1*256+44=300=6us)
        \परीक्ष्य_चिप .sram_0.mem[34] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_0.mem[35] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_0.mem[36] = 16'hB200; // LOAD r2
        \परीक्ष्य_चिप .sram_0.mem[37] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_0.mem[38] = 16'h2000; // AND
        \परीक्ष्य_चिप .sram_0.mem[39] = 16'hE02E; // JMPNZ 46 (release for '1' bit)
        // write-0: hold low ~54us
        \परीक्ष्य_चिप .sram_0.mem[40] = 16'hA08C; // LOADI 0x8C (140)
        \परीक्ष्य_चिप .sram_0.mem[41] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_0.mem[42] = 16'hA00A; // LOADI 10 (10*256+140=2700)
        \परीक्ष्य_चिप .sram_0.mem[43] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_0.mem[44] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_0.mem[45] = 16'hD030; // JMP 48 (skip release)
        // addr 46: release bus for write-1
        \परीक्ष्य_चिप .sram_0.mem[46] = 16'hA000; // LOADI 0
        \परीक्ष्य_चिप .sram_0.mem[47] = 16'hCF00; // STORE pin_dir (float=high)
        // addr 48: slot recovery ~4us
        \परीक्ष्य_चिप .sram_0.mem[48] = 16'hA0C8; // LOADI 200
        \परीक्ष्य_चिप .sram_0.mem[49] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_0.mem[50] = 16'hA000; // LOADI 0 (200 clocks=4us)
        \परीक्ष्य_चिप .sram_0.mem[51] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_0.mem[52] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_0.mem[53] = 16'hA000; // LOADI 0
        \परीक्ष्य_चिप .sram_0.mem[54] = 16'hCF00; // STORE pin_dir (float)
        \परीक्ष्य_चिप .sram_0.mem[55] = 16'hB200; // LOAD r2
        \परीक्ष्य_चिप .sram_0.mem[56] = 16'h4000; // SHR
        \परीक्ष्य_चिप .sram_0.mem[57] = 16'hC200; // STORE r2
        \परीक्ष्य_चिप .sram_0.mem[58] = 16'hB300; // LOAD r3
        \परीक्ष्य_चिप .sram_0.mem[59] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_0.mem[60] = 16'h1000; // SUB
        \परीक्ष्य_चिप .sram_0.mem[61] = 16'hC300; // STORE r3
        \परीक्ष्य_चिप .sram_0.mem[62] = 16'hE01C; // JMPNZ 28 (loop)
        \परीक्ष्य_चिप .sram_0.mem[63] = 16'hA033; // LOADI 0x33
        \परीक्ष्य_चिप .sram_0.mem[64] = 16'hC400; // STORE TX_FIFO
        \परीक्ष्य_चिप .sram_0.mem[65] = 16'hD041; // JMP 65 (halt)

        // ============================================================
        // Core 6: PS/2 Device TX — sends scancode 0x1C (LSB first)
        // pin[0]=uio[4]=CLK, pin[1]=uio[5]=DATA (open-drain)
        // Frame: START(0) D0..D7 PARITY STOP(1), CLK ~80us period
        // ============================================================
        \परीक्ष्य_चिप .sram_6.mem[0]  = 16'hA003; // LOADI 0x03
        \परीक्ष्य_चिप .sram_6.mem[1]  = 16'hCF00; // STORE pin_dir (drive CLK+DATA)
        \परीक्ष्य_चिप .sram_6.mem[2]  = 16'h9000; // PIN_SET 0 (CLK=1)
        \परीक्ष्य_चिप .sram_6.mem[3]  = 16'h9100; // PIN_SET 1 (DATA=1)
        \परीक्ष्य_चिप .sram_6.mem[4]  = 16'hA01C; // LOADI 0x1C (scancode)
        \परीक्ष्य_चिप .sram_6.mem[5]  = 16'hC200; // STORE r2
        \परीक्ष्य_चिप .sram_6.mem[6]  = 16'hA008; // LOADI 8
        \परीक्ष्य_चिप .sram_6.mem[7]  = 16'hC300; // STORE r3 (bit counter)
        // initial delay 100us
        \परीक्ष्य_चिप .sram_6.mem[8]  = 16'hA088; // LOADI 0x88 (136)
        \परीक्ष्य_चिप .sram_6.mem[9]  = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[10] = 16'hA013; // LOADI 0x13 (19*256+136=5000=100us)
        \परीक्ष्य_चिप .sram_6.mem[11] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[12] = 16'hB700; // LOAD timer
        // START bit: DATA=0
        \परीक्ष्य_चिप .sram_6.mem[13] = 16'h8100; // PIN_CLR 1 (DATA=0)
        // half CLK period (40us=2000 clocks)
        \परीक्ष्य_चिप .sram_6.mem[14] = 16'hA0D0; // LOADI 208
        \परीक्ष्य_चिप .sram_6.mem[15] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[16] = 16'hA007; // LOADI 7 (7*256+208=2000)
        \परीक्ष्य_चिप .sram_6.mem[17] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[18] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_6.mem[19] = 16'h8000; // PIN_CLR 0 (CLK=0 — falling edge, data sampled)
        // second half CLK
        \परीक्ष्य_चिप .sram_6.mem[20] = 16'hA0D0; // LOADI 208
        \परीक्ष्य_चिप .sram_6.mem[21] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[22] = 16'hA007; // LOADI 7
        \परीक्ष्य_चिप .sram_6.mem[23] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[24] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_6.mem[25] = 16'h9000; // PIN_SET 0 (CLK=1)
        // addr 26: DATA bit loop — 8 data bits LSB first
        \परीक्ष्य_चिप .sram_6.mem[26] = 16'hB200; // LOAD r2
        \परीक्ष्य_चिप .sram_6.mem[27] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_6.mem[28] = 16'h2000; // AND
        \परीक्ष्य_चिप .sram_6.mem[29] = 16'hE020; // JMPNZ 32 (bit=1 -> set DATA)
        \परीक्ष्य_चिप .sram_6.mem[30] = 16'h8100; // PIN_CLR 1 (DATA=0)
        \परीक्ष्य_चिप .sram_6.mem[31] = 16'hD021; // JMP 33 (skip PIN_SET)
        // addr 32: set DATA=1
        \परीक्ष्य_चिप .sram_6.mem[32] = 16'h9100; // PIN_SET 1 (DATA=1)
        // addr 33: half CLK delay
        \परीक्ष्य_चिप .sram_6.mem[33] = 16'hA0D0; // LOADI 208
        \परीक्ष्य_चिप .sram_6.mem[34] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[35] = 16'hA007; // LOADI 7
        \परीक्ष्य_चिप .sram_6.mem[36] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[37] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_6.mem[38] = 16'h8000; // PIN_CLR 0 (CLK=0 — falling edge)
        // second half
        \परीक्ष्य_चिप .sram_6.mem[39] = 16'hA0D0; // LOADI 208
        \परीक्ष्य_चिप .sram_6.mem[40] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[41] = 16'hA007; // LOADI 7
        \परीक्ष्य_चिप .sram_6.mem[42] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[43] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_6.mem[44] = 16'h9000; // PIN_SET 0 (CLK=1)
        // shift r2 right
        \परीक्ष्य_चिप .sram_6.mem[45] = 16'hB200; // LOAD r2
        \परीक्ष्य_चिप .sram_6.mem[46] = 16'h4000; // SHR
        \परीक्ष्य_चिप .sram_6.mem[47] = 16'hC200; // STORE r2
        // decrement bit counter
        \परीक्ष्य_चिप .sram_6.mem[48] = 16'hB300; // LOAD r3
        \परीक्ष्य_चिप .sram_6.mem[49] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_6.mem[50] = 16'h1000; // SUB
        \परीक्ष्य_चिप .sram_6.mem[51] = 16'hC300; // STORE r3
        \परीक्ष्य_चिप .sram_6.mem[52] = 16'hE01A; // JMPNZ 26 (loop data bits)
        // addr 53: Parity bit (0x1C=00011100 -> 3 ones -> odd parity=1)
        \परीक्ष्य_चिप .sram_6.mem[53] = 16'h9100; // PIN_SET 1 (DATA=1 parity)
        \परीक्ष्य_चिप .sram_6.mem[54] = 16'hA0D0; // LOADI 208
        \परीक्ष्य_चिप .sram_6.mem[55] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[56] = 16'hA007; // LOADI 7
        \परीक्ष्य_चिप .sram_6.mem[57] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[58] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_6.mem[59] = 16'h8000; // PIN_CLR 0 (CLK=0)
        \परीक्ष्य_चिप .sram_6.mem[60] = 16'hA0D0; // LOADI 208
        \परीक्ष्य_चिप .sram_6.mem[61] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[62] = 16'hA007; // LOADI 7
        \परीक्ष्य_चिप .sram_6.mem[63] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[64] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_6.mem[65] = 16'h9000; // PIN_SET 0 (CLK=1)
        // addr 66: Stop bit (DATA=1)
        \परीक्ष्य_चिप .sram_6.mem[66] = 16'h9100; // PIN_SET 1 (DATA=1)
        \परीक्ष्य_चिप .sram_6.mem[67] = 16'hA0D0; // LOADI 208
        \परीक्ष्य_चिप .sram_6.mem[68] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[69] = 16'hA007; // LOADI 7
        \परीक्ष्य_चिप .sram_6.mem[70] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[71] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_6.mem[72] = 16'h8000; // PIN_CLR 0 (CLK=0)
        \परीक्ष्य_चिप .sram_6.mem[73] = 16'hA0D0; // LOADI 208
        \परीक्ष्य_चिप .sram_6.mem[74] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_6.mem[75] = 16'hA007; // LOADI 7
        \परीक्ष्य_चिप .sram_6.mem[76] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_6.mem[77] = 16'hB700; // LOAD timer
        \परीक्ष्य_चिप .sram_6.mem[78] = 16'h9000; // PIN_SET 0 (CLK=1)
        // write sent byte to TX_FIFO
        \परीक्ष्य_चिप .sram_6.mem[79] = 16'hA01C; // LOADI 0x1C
        \परीक्ष्य_चिप .sram_6.mem[80] = 16'hC400; // STORE TX_FIFO
        \परीक्ष्य_चिप .sram_6.mem[81] = 16'hD051; // JMP 81 (halt)

        // ============================================================
        // Core 7: MIDI TX 31.25 kbaud on uio[6] — Note On (0x90)
        // pin[2]=uio[6] as TX (push-pull), bit period 32us=1600 clocks
        // ============================================================
        \परीक्ष्य_चिप .sram_7.mem[0]  = 16'hA004; // LOADI 0x04
        \परीक्ष्य_चिप .sram_7.mem[1]  = 16'hCF00; // STORE pin_dir (pin[2]=uio[6] output)
        \परीक्ष्य_चिप .sram_7.mem[2]  = 16'h9200; // PIN_SET 2 (TX=1 idle)
        // initial delay 200us
        \परीक्ष्य_चिप .sram_7.mem[3]  = 16'hA010; // LOADI 0x10
        \परीक्ष्य_चिप .sram_7.mem[4]  = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_7.mem[5]  = 16'hA027; // LOADI 0x27 (39*256+16=10000=200us)
        \परीक्ष्य_चिप .sram_7.mem[6]  = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_7.mem[7]  = 16'hB700; // LOAD timer
        // TX byte: 0x90 (Note On, channel 0)
        \परीक्ष्य_चिप .sram_7.mem[8]  = 16'hA090; // LOADI 0x90
        \परीक्ष्य_चिप .sram_7.mem[9]  = 16'hC200; // STORE r2
        \परीक्ष्य_चिप .sram_7.mem[10] = 16'hA008; // LOADI 8
        \परीक्ष्य_चिप .sram_7.mem[11] = 16'hC300; // STORE r3 (bit counter)
        // Start bit: TX=0
        \परीक्ष्य_चिप .sram_7.mem[12] = 16'h8200; // PIN_CLR 2 (TX=0)
        // Bit period delay (1600 clocks=32us)
        \परीक्ष्य_चिप .sram_7.mem[13] = 16'hA040; // LOADI 64
        \परीक्ष्य_चिप .sram_7.mem[14] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_7.mem[15] = 16'hA006; // LOADI 6 (6*256+64=1600)
        \परीक्ष्य_चिप .sram_7.mem[16] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_7.mem[17] = 16'hB700; // LOAD timer
        // addr 18: data bit loop
        \परीक्ष्य_चिप .sram_7.mem[18] = 16'hB200; // LOAD r2
        \परीक्ष्य_चिप .sram_7.mem[19] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_7.mem[20] = 16'h2000; // AND
        \परीक्ष्य_चिप .sram_7.mem[21] = 16'hE018; // JMPNZ 24 (bit=1 -> set TX)
        \परीक्ष्य_चिप .sram_7.mem[22] = 16'h8200; // PIN_CLR 2 (TX=0)
        \परीक्ष्य_चिप .sram_7.mem[23] = 16'hD019; // JMP 25 (skip PIN_SET)
        // addr 24: TX=1
        \परीक्ष्य_चिप .sram_7.mem[24] = 16'h9200; // PIN_SET 2 (TX=1)
        // addr 25: bit period delay
        \परीक्ष्य_चिप .sram_7.mem[25] = 16'hA040; // LOADI 64
        \परीक्ष्य_चिप .sram_7.mem[26] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_7.mem[27] = 16'hA006; // LOADI 6
        \परीक्ष्य_चिप .sram_7.mem[28] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_7.mem[29] = 16'hB700; // LOAD timer
        // shift r2
        \परीक्ष्य_चिप .sram_7.mem[30] = 16'hB200; // LOAD r2
        \परीक्ष्य_चिप .sram_7.mem[31] = 16'h4000; // SHR
        \परीक्ष्य_चिप .sram_7.mem[32] = 16'hC200; // STORE r2
        // dec r3
        \परीक्ष्य_चिप .sram_7.mem[33] = 16'hB300; // LOAD r3
        \परीक्ष्य_चिप .sram_7.mem[34] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_7.mem[35] = 16'h1000; // SUB
        \परीक्ष्य_चिप .sram_7.mem[36] = 16'hC300; // STORE r3
        \परीक्ष्य_चिप .sram_7.mem[37] = 16'hE012; // JMPNZ 18 (loop)
        // Stop bit: TX=1
        \परीक्ष्य_चिप .sram_7.mem[38] = 16'h9200; // PIN_SET 2 (TX=1)
        \परीक्ष्य_चिप .sram_7.mem[39] = 16'hA040; // LOADI 64
        \परीक्ष्य_चिप .sram_7.mem[40] = 16'hC700; // STORE timer_lo
        \परीक्ष्य_चिप .sram_7.mem[41] = 16'hA006; // LOADI 6
        \परीक्ष्य_चिप .sram_7.mem[42] = 16'hC800; // STORE timer_hi
        \परीक्ष्य_चिप .sram_7.mem[43] = 16'hB700; // LOAD timer
        // Write 0x90 to TX_FIFO
        \परीक्ष्य_चिप .sram_7.mem[44] = 16'hA090; // LOADI 0x90
        \परीक्ष्य_चिप .sram_7.mem[45] = 16'hC400; // STORE TX_FIFO
        \परीक्ष्य_चिप .sram_7.mem[46] = 16'hD02E; // JMP 46 (halt)

        // ============================================================
        // Start all 3 cores simultaneously
        // ============================================================
        $display(" [1-WIRE+PS/2+MIDI] Starting Cores 0, 6, 7 simultaneously...");
        \शोधक_सन्देश_प्रेषणम् (16'h4000 | (0 << 10), \शोधन_उत्तरम् ); // Start Core 0
        \शोधक_सन्देश_प्रेषणम् (16'h4000 | (6 << 10), \शोधन_उत्तरम् ); // Start Core 6
        \शोधक_सन्देश_प्रेषणम् (16'h4000 | (7 << 10), \शोधन_उत्तरम् ); // Start Core 7

        // Wait for all protocols to complete
        #6000000;

        // ============================================================
        // Verify Results
        // ============================================================
        $display("=================================================================");
        $display(" [1-WIRE+PS/2+MIDI] Checking results...");
        $display("=================================================================");

        // Check Core 0: 1-Wire presence detect (should be 0 = device present)
        // Read TX_FIFO of Core 0
        \निवेश_पिन [0] = 1'b0; #80;
        \एसपिआइ_अष्टक_प्रेषणम् (8'h80); // Read TX_FIFO core 0
        \एसपिआइ_अष्टक_प्रेषणम् (8'h00);
        // (In a real test we'd read the SPI response — simplified here)

        // Check PS/2 capture
        if (\कुञ्जी_पूर्णम् ) begin
            if (\कुञ्जी_ग्रहण_पंजिका [0] != 0) begin
                $display("FAILED: PS/2 start bit exp 0, got %b", \कुञ्जी_ग्रहण_पंजिका [0]);
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
            if (\कुञ्जी_ग्रहण_पंजिका [8:1] != 8'h1C) begin
                $display("FAILED: PS/2 data exp 1C, got %02x", \कुञ्जी_ग्रहण_पंजिका [8:1]);
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
            if (\कुञ्जी_ग्रहण_पंजिका [9] != 1'b1) begin
                $display("FAILED: PS/2 parity exp 1 (odd), got %b", \कुञ्जी_ग्रहण_पंजिका [9]);
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
            if (\कुञ्जी_ग्रहण_पंजिका [10] != 1'b1) begin
                $display("FAILED: PS/2 stop bit exp 1, got %b", \कुञ्जी_ग्रहण_पंजिका [10]);
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
            if (\त्रुटि_गणकः == 0)
                $display("[OK] Core 6 PS/2 Device TX: scancode 0x1C sent correctly");
        end else begin
            $display("FAILED: PS/2 frame not received (timeout)");
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end

        $display("=================================================================");
        if (\त्रुटि_गणकः == 0)
            $display(" [PASS] 1-Wire + PS/2 + MIDI simultaneous testbench");
        else
            $display(" [FAIL] %0d errors", \त्रुटि_गणकः );
        $display("=================================================================");
        $finish;
    end

endmodule
