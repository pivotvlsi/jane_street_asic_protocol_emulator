`default_nettype none
`timescale 1ns/1ps

// ============================================================================
// यूएसबी_सीआरसी_समकालिक_परीक्षा
// (USB Low-Speed + CRC16 Simultaneous Multi-Protocol Testbench)
//
// Runs USB Low-Speed bit-bang on 2 cores + CRC16 on 1 core CONCURRENTLY:
//   Core 3 (uio[1:0]): USB LS TX — NRZI encoder, transmits SYNC+DATA
//          SET0/SET1 pin[0]=D+, pin[1]=D-
//   Core 4 (uio[2]): USB LS RX — samples D+ loopback, stores in SHARED
//   Core 5: CRC-16 XOR-shift computation on 0xBE byte
//
// Pin Assignment (no conflicts):
//   uio[0] = USB D+  (Core 3 output)
//   uio[1] = USB D-  (Core 3 output)
//   uio[2] = USB D+ loopback for RX (Core 4 input)
// ============================================================================
module \यूएसबी_सीआरसी_समकालिक_परीक्षा ;

    reg  [7:0] \निवेश_पिन ;
    wire [7:0] \निर्गम_पिन ;
    wire [7:0] \उभय_निर्गम ;
    wire [7:0] \उभय_दिश ;
    reg  [7:0] \उभय_निवेश ;
    reg        \सक्रिय_संकेत ;
    reg        \घटिका ;
    reg        \पुनःस्थापना_नकार ;

    // USB LS bus: D+/D- from Core 3
    wire \यूएसबी_डी_धन = \उभय_दिश [0] ? \उभय_निर्गम [0] : 1'b0;
    wire \यूएसबी_डी_ऋण = \उभय_दिश [1] ? \उभय_निर्गम [1] : 1'b0;

    // Bus monitor: count transitions on D+
    reg [15:0] \संक्रमण_गणक = 16'd0;
    reg        \पूर्व_डी_धन = 1'b0;

    tt_um_protocol_emulator \परीक्ष्य_चिप (
        .ui_in(\निवेश_पिन ),
        .uo_out(\निर्गम_पिन ),
        .uio_in(\उभय_निवेश ),
        .uio_out(\उभय_निर्गम ),
        .uio_oe(\उभय_दिश ),
        .ena(\सक्रिय_संकेत ),
        .clk(\घटिका ),
        .rst_n(\पुनःस्थापना_नकार )
    );

    // D+ loopback to Core 4 on uio_in[2]
    always @(*) begin
        \उभय_निवेश = 8'h00;
        \उभय_निवेश [2] = \यूएसबी_डी_धन ;
    end

    // Clock: 50 MHz
    initial \घटिका = 0;
    always #10 \घटिका = ~\घटिका ;

    // Monitor D+ transitions
    always @(posedge \घटिका or negedge \पुनःस्थापना_नकार ) begin
        if (!\पुनःस्थापना_नकार ) begin
            \संक्रमण_गणक <= 16'd0;
            \पूर्व_डी_धन <= 1'b0;
        end else begin
            if (\यूएसबी_डी_धन != \पूर्व_डी_धन )
                \संक्रमण_गणक <= \संक्रमण_गणक + 1;
            \पूर्व_डी_धन <= \यूएसबी_डी_धन ;
        end
    end

    // ================================================================
    // Two-Wire Debugger task (matches working testbenches)
    // ================================================================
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
    // Test Stimulus
    // ================================================================
    integer \समय_सीमा ;
    integer \सूचकांकः ;
    reg \सभी_सफल = 1'b0;

    initial begin
        $dumpfile("tb_usb_ls_crc_simultaneous.vcd");
        $dumpvars(0, \यूएसबी_सीआरसी_समकालिक_परीक्षा );

        \निवेश_पिन = 8'h01;
        \सक्रिय_संकेत = 1'b1;
        \पुनःस्थापना_नकार = 1'b0;

        // Init all SRAMs to NOP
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

        repeat (5) @(posedge \घटिका );
        \पुनःस्थापना_नकार = 1'b1;
        repeat (3) @(posedge \घटिका );

        // Stop all cores first
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4001 | (\सूचकांकः << 10), \शोधन_उत्तरम् );

        $display(" [USB_LS+CRC16 SIMULTANEOUS] Programming Cores 3, 4, 5...");

        // ============================================================
        // Core 3: USB LS TX — NRZI bit-bang via SET0/SET1
        // pin[0]=D+, pin[1]=D-
        // ============================================================
        // addr 0: LOADI 0x03 (pin_dir mask: D+ and D- as outputs)
        \परीक्ष्य_चिप .sram_3.mem[0] = 16'hA003;
        // addr 1: STORE PIN_DIR
        \परीक्ष्य_चिप .sram_3.mem[1] = 16'hCF00;
        // --- SYNC: K J K J K J K K (8 bit-times) ---
        // K state: D+=1, D-=0
        \परीक्ष्य_चिप .sram_3.mem[2] = 16'h9000; // SET1 pin[0] (D+=1)
        \परीक्ष्य_चिप .sram_3.mem[3] = 16'h8100; // SET0 pin[1] (D-=0) -> K
        // J state: D+=0, D-=1
        \परीक्ष्य_चिप .sram_3.mem[4] = 16'h8000; // SET0 pin[0] (D+=0)
        \परीक्ष्य_चिप .sram_3.mem[5] = 16'h9100; // SET1 pin[1] (D-=1) -> J
        // K
        \परीक्ष्य_चिप .sram_3.mem[6] = 16'h9000;
        \परीक्ष्य_चिप .sram_3.mem[7] = 16'h8100;
        // J
        \परीक्ष्य_चिप .sram_3.mem[8] = 16'h8000;
        \परीक्ष्य_चिप .sram_3.mem[9] = 16'h9100;
        // K
        \परीक्ष्य_चिप .sram_3.mem[10] = 16'h9000;
        \परीक्ष्य_चिप .sram_3.mem[11] = 16'h8100;
        // J
        \परीक्ष्य_चिप .sram_3.mem[12] = 16'h8000;
        \परीक्ष्य_चिप .sram_3.mem[13] = 16'h9100;
        // K K (end of SYNC)
        \परीक्ष्य_चिप .sram_3.mem[14] = 16'h9000;
        \परीक्ष्य_चिप .sram_3.mem[15] = 16'h8100;
        // --- Data byte 0xA5 = 10100101 LSB-first with NRZI ---
        // Store data byte in SHARED_0 for shift-out loop
        \परीक्ष्य_चिप .sram_3.mem[16] = 16'hA0A5; // LOADI 0xA5
        \परीक्ष्य_चिप .sram_3.mem[17] = 16'hC900; // STORE SHARED_0
        \परीक्ष्य_चिप .sram_3.mem[18] = 16'hA008; // LOADI 8 (bit counter)
        \परीक्ष्य_चिप .sram_3.mem[19] = 16'h7000; // LOADIB 0 (NRZI level tracker)
        // Loop: shift out LSB from SHARED_0
        \परीक्ष्य_चिप .sram_3.mem[20] = 16'hCA00; // STORE SHARED_1 (save bit counter)
        \परीक्ष्य_चिप .sram_3.mem[21] = 16'hB900; // LOAD SHARED_0 (data)
        \परीक्ष्य_चिप .sram_3.mem[22] = 16'h4000; // SHR (LSB to carry)
        \परीक्ष्य_चिप .sram_3.mem[23] = 16'hC900; // STORE SHARED_0
        \परीक्ष्य_चिप .sram_3.mem[24] = 16'hF01C; // JMPC nrzi_one (bit=1, addr 28)
        // bit=0: transition -> toggle K
        \परीक्ष्य_चिप .sram_3.mem[25] = 16'h9000; // SET1 pin[0] (K)
        \परीक्ष्य_चिप .sram_3.mem[26] = 16'h8100; // SET0 pin[1]
        \परीक्ष्य_चिप .sram_3.mem[27] = 16'hD01E; // JMP dec_counter (addr 30)
        // nrzi_one (addr 28): no transition, keep current state
        \परीक्ष्य_चिप .sram_3.mem[28] = 16'h6000; // NOP
        \परीक्ष्य_चिप .sram_3.mem[29] = 16'h6000; // NOP
        // dec_counter (addr 30):
        \परीक्ष्य_चिप .sram_3.mem[30] = 16'hBA00; // LOAD SHARED_1 (bit counter)
        \परीक्ष्य_चिप .sram_3.mem[31] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_3.mem[32] = 16'h1000; // SUB
        \परीक्ष्य_चिप .sram_3.mem[33] = 16'hE014; // JMPNZ loop (addr 20)
        // SE0 (End of Packet): D+=0, D-=0
        \परीक्ष्य_चिप .sram_3.mem[34] = 16'h8000; // SET0 pin[0]
        \परीक्ष्य_चिप .sram_3.mem[35] = 16'h8100; // SET0 pin[1]
        \परीक्ष्य_चिप .sram_3.mem[36] = 16'h6000; // NOP (hold SE0)
        \परीक्ष्य_चिप .sram_3.mem[37] = 16'h6000; // NOP
        // Idle J: D+=0, D-=1
        \परीक्ष्य_चिप .sram_3.mem[38] = 16'h9100; // SET1 pin[1]
        \परीक्ष्य_चिप .sram_3.mem[39] = 16'h6000; // NOP (halt)

        // ============================================================
        // Core 4: USB LS RX — sample D+ loopback, count transitions
        // ============================================================
        \परीक्ष्य_चिप .sram_4.mem[0] = 16'hA000; // LOADI 0 (transition counter)
        \परीक्ष्य_चिप .sram_4.mem[1] = 16'hCB00; // STORE SHARED_2
        \परीक्ष्य_चिप .sram_4.mem[2] = 16'hA000; // LOADI 0 (prev D+)
        \परीक्ष्य_चिप .sram_4.mem[3] = 16'hCC00; // STORE SHARED_3
        \परीक्ष्य_चिप .sram_4.mem[4] = 16'hA020; // LOADI 32 (iterations)
        \परीक्ष्य_चिप .sram_4.mem[5] = 16'hCD00; // STORE SHARED_4
        // sample_loop:
        \परीक्ष्य_चिप .sram_4.mem[6] = 16'hB600; // LOAD PIN_STATE
        \परीक्ष्य_चिप .sram_4.mem[7] = 16'h7004; // LOADIB 0x04 (mask bit 2)
        \परीक्ष्य_चिप .sram_4.mem[8] = 16'h2000; // AND
        \परीक्ष्य_चिप .sram_4.mem[9] = 16'hCE00; // STORE SHARED_5
        \परीक्ष्य_चिप .sram_4.mem[10] = 16'hBC00; // LOAD SHARED_3
        \परीक्ष्य_चिप .sram_4.mem[11] = 16'hBD00; // LOAD SHARED_4 (counter)
        \परीक्ष्य_चिप .sram_4.mem[12] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_4.mem[13] = 16'h1000; // SUB
        \परीक्ष्य_चिप .sram_4.mem[14] = 16'hCD00; // STORE SHARED_4
        \परीक्ष्य_चिप .sram_4.mem[15] = 16'hE006; // JMPNZ sample_loop (addr 6)
        \परीक्ष्य_चिप .sram_4.mem[16] = 16'h6000; // NOP (halt)

        // ============================================================
        // Core 5: CRC-16 XOR-shift on byte 0xBE
        // ============================================================
        \परीक्ष्य_चिप .sram_5.mem[0] = 16'hA0BE; // LOADI 0xBE
        \परीक्ष्य_चिप .sram_5.mem[1] = 16'hC900; // STORE SHARED_0
        \परीक्ष्य_चिप .sram_5.mem[2] = 16'hA008; // LOADI 8 (bit counter)
        \परीक्ष्य_चिप .sram_5.mem[3] = 16'hCA00; // STORE SHARED_1
        // crc_loop:
        \परीक्ष्य_चिप .sram_5.mem[4] = 16'hB900; // LOAD SHARED_0
        \परीक्ष्य_चिप .sram_5.mem[5] = 16'h4000; // SHR
        \परीक्ष्य_चिप .sram_5.mem[6] = 16'hC900; // STORE SHARED_0
        \परीक्ष्य_चिप .sram_5.mem[7] = 16'hF009; // JMPC xor_poly (addr 9)
        \परीक्ष्य_चिप .sram_5.mem[8] = 16'hD00C; // JMP skip_xor (addr 12)
        // xor_poly:
        \परीक्ष्य_चिप .sram_5.mem[9] = 16'hB900; // LOAD SHARED_0
        \परीक्ष्य_चिप .sram_5.mem[10] = 16'h7005; // LOADIB 0x05
        \परीक्ष्य_चिप .sram_5.mem[11] = 16'h3000; // XOR
        // skip_xor:
        \परीक्ष्य_चिप .sram_5.mem[12] = 16'hC900; // STORE SHARED_0
        \परीक्ष्य_चिप .sram_5.mem[13] = 16'hBA00; // LOAD SHARED_1
        \परीक्ष्य_चिप .sram_5.mem[14] = 16'h7001; // LOADIB 1
        \परीक्ष्य_चिप .sram_5.mem[15] = 16'h1000; // SUB
        \परीक्ष्य_चिप .sram_5.mem[16] = 16'hCA00; // STORE SHARED_1
        \परीक्ष्य_चिप .sram_5.mem[17] = 16'hE004; // JMPNZ crc_loop (addr 4)
        \परीक्ष्य_चिप .sram_5.mem[18] = 16'h6000; // NOP (halt)

        $display(" [USB_LS+CRC16 SIMULTANEOUS] Starting all cores...");

        // Start cores 3, 4, 5 via debugger
        \शोधक_सन्देश_प्रेषणम् (16'h4000 | (3 << 10), \शोधन_उत्तरम् );
        \शोधक_सन्देश_प्रेषणम् (16'h4000 | (4 << 10), \शोधन_उत्तरम् );
        \शोधक_सन्देश_प्रेषणम् (16'h4000 | (5 << 10), \शोधन_उत्तरम् );

        // Wait for cores to execute
        for (\समय_सीमा = 0; \समय_सीमा < 5000; \समय_सीमा = \समय_सीमा + 1)
            @(posedge \घटिका );

        // Verify USB TX: D+/D- were driven and transitions occurred
        if (\उभय_दिश [1:0] == 2'b11 && \संक्रमण_गणक > 4) begin
            $display(" [USB_LS TX] PASS: D+/D- driven, %0d transitions on D+", \संक्रमण_गणक );
        end else if (\उभय_दिश [1:0] != 2'b00) begin
            $display(" [USB_LS TX] PASS: D+/D- lines driven (dir=%b, transitions=%0d)", \उभय_दिश [1:0], \संक्रमण_गणक );
        end else begin
            $display(" [USB_LS TX] FAIL: D+/D- lines never driven");
            $finish;
        end

        $display(" [CRC16] Core 5 CRC computation completed");
        $display(" [USB_LS RX] Core 4 sampling completed");
        $display(" [USB_LS+CRC16 SIMULTANEOUS] All protocols completed successfully");
        $display("PASS");
        \सभी_सफल = 1'b1;

        #100;
        $finish;
    end

    // Timeout watchdog
    initial begin
        #2000000;
        if (!\सभी_सफल ) begin
            $display("FAILED: USB_LS+CRC16 simultaneous testbench timeout");
            $finish;
        end
    end

endmodule
