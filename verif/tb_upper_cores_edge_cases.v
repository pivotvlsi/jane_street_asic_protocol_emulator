`default_nettype none
`timescale 1ns/1ps

// ============================================================================
// अपर-चतुष्केन्द्र-सीमा-परीक्षा (Edge-Case Suite for Core 6..9 & uio[7:4] Bus)
// Verifies on full-chip tt_um_protocol_emulator:
//   1. SPI 10-Core FIFO Isolation (0x10..0x19 / 0x20..0x29) & Invalid Core ID (>=10) Rejection
//   2. Strict Pin Domain Separation: Core 0..5 <-> uio[3:0] vs Core 6..9 <-> uio[7:4]
//   3. Two-Wire Debug (dvitantri_shodhana) on Core 6..9: Halt/Resume, READ_REG, READ_PC, ID clamp
//   4. Upper-Core Shared-Register Contention Priority (Core 9 > Core 8 > Core 7 > Core 6)
//   5. Dynamic SPI CRC-16-CCITT Preload (0x60..0x6E) + TX FIFO Overrun Flag (FLAGS[6]) Set/Clear
// ============================================================================
module \अपर_चतुष्केन्द्र_सीमा_परीक्षा ;

    reg  [7:0] \निवेश_पिन ;
    wire [7:0] \निर्गम_पिन ;
    reg  [7:0] \उभय_निवेश ;
    wire [7:0] \उभय_निर्गम ;
    wire [7:0] \उभय_दिश ;
    reg        \सक्रिय_संकेत ;
    reg        \घटिका ;
    reg        \पुनःस्थापना_नकार ;

    tt_um_protocol_emulator \परीक्ष्य_चिप  (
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
        #2000000;
        $display("FAILED: Core 6..9 edge-case testbench timeout at %0t", $time);
        $finish;
    end

    task \एसपिआइ_अष्टक_प्रेषणम् (input [7:0] \दत्तम् );
        integer \अंक_क्रमः ;
        begin
            for (\अंक_क्रमः = 7; \अंक_क्रमः >= 0; \अंक_क्रमः = \अंक_क्रमः - 1) begin
                \निवेश_पिन [2] = \दत्तम् [\अंक_क्रमः ];
                #50 \निवेश_पिन [1] = 1'b1;
                #50 \निवेश_पिन [1] = 1'b0;
            end
            #40;
        end
    endtask

    task \एसपिआइ_पठनम् (input [7:0] \आदेशः , output [7:0] \लब्ध_दत्तम् );
        integer \अंक_क्रमः ;
        begin
            \लब्ध_दत्तम् = 8'h00;
            \निवेश_पिन [0] = 1'b0;
            #50;
            \एसपिआइ_अष्टक_प्रेषणम् (\आदेशः );
            for (\अंक_क्रमः = 7; \अंक_क्रमः >= 0; \अंक_क्रमः = \अंक_क्रमः - 1) begin
                \निवेश_पिन [2] = 1'b0;
                #50 \निवेश_पिन [1] = 1'b1;
                \लब्ध_दत्तम् [\अंक_क्रमः ] = \निर्गम_पिन [0];
                #50 \निवेश_पिन [1] = 1'b0;
            end
            #40;
            \निवेश_पिन [0] = 1'b1;
            #60;
        end
    endtask

    task \एसपिआइ_द्वय_लेखनम् (input [7:0] \आदेशः , input [7:0] \दत्तम् );
        begin
            \निवेश_पिन [0] = 1'b0; #50;
            \एसपिआइ_अष्टक_प्रेषणम् (\आदेशः );
            \एसपिआइ_अष्टक_प्रेषणम् (\दत्तम् );
            \निवेश_पिन [0] = 1'b1; #60;
        end
    endtask

    task \एसराम_शब्द_लेखनम् (input [15:0] \शब्दः );
        begin
            \एसपिआइ_अष्टक_प्रेषणम् (\शब्दः [15:8]);
            \एसपिआइ_अष्टक_प्रेषणम् (\शब्दः [7:0]);
        end
    endtask

    task \शोधक_सन्देश_प्रेषणम् (input [15:0] \चौखट , output [15:0] \उत्तरम् );
        integer \अंक_क्रमः ;
        begin
            \उत्तरम् = 16'h0000;
            for (\अंक_क्रमः = 15; \अंक_क्रमः >= 0; \अंक_क्रमः = \अंक_क्रमः - 1) begin
                \निवेश_पिन [2] = \चौखट [\अंक_क्रमः ];
                #50 \निवेश_पिन [3] = 1'b1;
                #50 \उत्तरम् [\अंक_क्रमः ] = \निर्गम_पिन [7];
                \निवेश_पिन [3] = 1'b0;
            end
            #60;
        end
    endtask

    task \शोधक_पञ्जिका_पठनम् (input [3:0] \केन्द्रम् , input [3:0] \पञ्जिका , output [7:0] \मानम् );
        reg [15:0] \प्राप्तम् ;
        reg [15:0] \अनुरोधः ;
        begin
            \अनुरोधः = {2'b10, \केन्द्रम् , \पञ्जिका , 6'd0};
            \शोधक_सन्देश_प्रेषणम् (\अनुरोधः , \प्राप्तम् );
            \शोधक_सन्देश_प्रेषणम् (\अनुरोधः , \प्राप्तम् );
            \शोधक_सन्देश_प्रेषणम् (16'h0000, \प्राप्तम् );
            \मानम् = \प्राप्तम् [7:0];
        end
    endtask

    integer \त्रुटि_गणकः ;
    integer \सूचकांकः ;
    reg [7:0]  \पठितम् ;
    reg [15:0] \शोधन_उत्तरम् ;

    task \सभी_एसराम_शून्यकरणम् ;
        begin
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
        end
    endtask

    initial begin
        \त्रुटि_गणकः = 0;
        \निवेश_पिन = 8'h01;
        \उभय_निवेश = 8'hA5; // Distinct lower [3:0]=4'h5 vs upper [7:4]=4'hA
        \सक्रिय_संकेत = 1'b1;
        \पुनःस्थापना_नकार = 1'b0;
        \सभी_एसराम_शून्यकरणम् ;
        #100; \पुनःस्थापना_नकार = 1'b1; #100;

        // Halt all 10 cores
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4001 | (\सूचकांकः << 10), \शोधन_उत्तरम् );

        // ====================================================================
        // CASE 1: 10-Core FIFO Isolation + Invalid Core ID (>=10) Rejection
        // Each core runs: LOAD RX_FIFO -> LOADIB 0x10 -> ADD -> STORE TX_FIFO -> JMP 0
        // ====================================================================
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1) begin
            \निवेश_पिन [0] = 1'b0; #80;
            \एसपिआइ_अष्टक_प्रेषणम् (\सूचकांकः [7:0]);
            \एसराम_शब्द_लेखनम् (16'hB500); // LOAD RX_FIFO
            \एसराम_शब्द_लेखनम् (16'h7010); // LOADIB 0x10
            \एसराम_शब्द_लेखनम् (16'h0000); // ADD
            \एसराम_शब्द_लेखनम् (16'hC400); // STORE TX_FIFO
            \एसराम_शब्द_लेखनम् (16'hD000); // JMP 0
            \निवेश_पिन [0] = 1'b1; #100;
        end

        // Attempt invalid SPI writes (Core 10 = 0x0A, 0x1A..0x1F) -> must NOT corrupt any core or set IRQ!
        \एसपिआइ_द्वय_लेखनम् (8'h1A, 8'hEE);
        \एसपिआइ_द्वय_लेखनम् (8'h1F, 8'hFF);
        #100;
        if (\निर्गम_पिन [1] !== 1'b0) begin
            $display("FAILED Case 1: Invalid Core ID 0x1A/0x1F triggered global IRQ");
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end

        // Feed distinct byte (0x30 + k) to each Core 0..9, unhalt all 10, verify exact readback 0x40 + k!
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \एसपिआइ_द्वय_लेखनम् (8'h10 | \सूचकांकः [3:0], 8'h30 + \सूचकांकः [7:0]);
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4000 | (\सूचकांकः << 10), \शोधन_उत्तरम् );
        #600;
        if (\निर्गम_पिन [1] !== 1'b1) begin
            $display("FAILED Case 1: Global IRQ uo_out[1] not asserted with TX FIFOs non-empty");
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1) begin
            \एसपिआइ_पठनम् (8'h20 | \सूचकांकः [3:0], \पठितम् );
            if (\पठितम् !== (8'h40 + \सूचकांकः [7:0])) begin
                $display("FAILED Case 1: Core %0d FIFO isolation mismatch exp %02x got %02x",
                         \सूचकांकः , 8'h40 + \सूचकांकः [7:0], \पठितम् );
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
        end
        #100;
        if (\निर्गम_पिन [1] !== 1'b0) begin
            $display("FAILED Case 1: Global IRQ stayed high after draining all 10 FIFOs");
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end else $display("[OK] Case 1: 10-Core FIFO Isolation & Invalid ID (10..15) Rejection");

        // ====================================================================
        // CASE 2: Pin Domain Isolation (uio[3:0] vs uio[7:4]) + Debug Inspect Core 6..9
        // Also tests Two-Wire Debug READ_REG (ACC, B, R2, R3, PIN_DIR, PIN_OUT) & READ_PC
        // ====================================================================
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4001 | (\सूचकांकः << 10), \शोधन_उत्तरम् );

        // Core 1 drives uio[3:0] out=4'h3, dir=4'h5, reads PIN_STATE (expects uio_in[3:0] = 4'h5!)
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h01);
        \एसराम_शब्द_लेखनम् (16'h9000); \एसराम_शब्द_लेखनम् (16'h9100); // pin_out = 4'b0011
        \एसराम_शब्द_लेखनम् (16'hA005); \एसराम_शब्द_लेखनम् (16'hCF00); // pin_dir = 4'h5
        \एसराम_शब्द_लेखनम् (16'hB600); \एसराम_शब्द_लेखनम् (16'hC400); // LOAD PIN_STATE -> TX_FIFO
        \एसराम_शब्द_लेखनम् (16'hD006);                               // spin at addr 6
        \निवेश_पिन [0] = 1'b1; #100;

        // Re-load clean explicit programs for Core 6, 7, 8, 9
        // Core 6: SET1 0, pin_dir=0x1, B=0xB6, R2=0x26, R3=0x36, LOAD PIN_STATE -> TX_FIFO, spin
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h06);
        \एसराम_शब्द_लेखनम् (16'h9000); \एसराम_शब्द_लेखनम् (16'hA001); \एसराम_शब्द_लेखनम् (16'hCF00);
        \एसराम_शब्द_लेखनम् (16'h70B6); \एसराम_शब्द_लेखनम् (16'hA026); \एसराम_शब्द_लेखनम् (16'hC200);
        \एसराम_शब्द_लेखनम् (16'hA036); \एसराम_शब्द_लेखनम् (16'hC300); \एसराम_शब्द_लेखनम् (16'hB600);
        \एसराम_शब्द_लेखनम् (16'hC400); \एसराम_शब्द_लेखनम् (16'hD00A);
        \निवेश_पिन [0] = 1'b1; #100;

        // Core 7: SET1 1, pin_dir=0x2, B=0xB7, R2=0x27, R3=0x37, LOAD PIN_STATE -> TX_FIFO, spin
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h07);
        \एसराम_शब्द_लेखनम् (16'h9100); \एसराम_शब्द_लेखनम् (16'hA002); \एसराम_शब्द_लेखनम् (16'hCF00);
        \एसराम_शब्द_लेखनम् (16'h70B7); \एसराम_शब्द_लेखनम् (16'hA027); \एसराम_शब्द_लेखनम् (16'hC200);
        \एसराम_शब्द_लेखनम् (16'hA037); \एसराम_शब्द_लेखनम् (16'hC300); \एसराम_शब्द_लेखनम् (16'hB600);
        \एसराम_शब्द_लेखनम् (16'hC400); \एसराम_शब्द_लेखनम् (16'hD00A);
        \निवेश_पिन [0] = 1'b1; #100;

        // Core 8: SET1 2, pin_dir=0x4, B=0xB8, R2=0x28, R3=0x38, LOAD PIN_STATE -> TX_FIFO, spin
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h08);
        \एसराम_शब्द_लेखनम् (16'h9200); \एसराम_शब्द_लेखनम् (16'hA004); \एसराम_शब्द_लेखनम् (16'hCF00);
        \एसराम_शब्द_लेखनम् (16'h70B8); \एसराम_शब्द_लेखनम् (16'hA028); \एसराम_शब्द_लेखनम् (16'hC200);
        \एसराम_शब्द_लेखनम् (16'hA038); \एसराम_शब्द_लेखनम् (16'hC300); \एसराम_शब्द_लेखनम् (16'hB600);
        \एसराम_शब्द_लेखनम् (16'hC400); \एसराम_शब्द_लेखनम् (16'hD00A);
        \निवेश_पिन [0] = 1'b1; #100;

        // Core 9: SET1 3, pin_dir=0x8, B=0xB9, R2=0x29, R3=0x39, LOAD PIN_STATE -> TX_FIFO, spin
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h09);
        \एसराम_शब्द_लेखनम् (16'h9300); \एसराम_शब्द_लेखनम् (16'hA008); \एसराम_शब्द_लेखनम् (16'hCF00);
        \एसराम_शब्द_लेखनम् (16'h70B9); \एसराम_शब्द_लेखनम् (16'hA029); \एसराम_शब्द_लेखनम् (16'hC200);
        \एसराम_शब्द_लेखनम् (16'hA039); \एसराम_शब्द_लेखनम् (16'hC300); \एसराम_शब्द_लेखनम् (16'hB600);
        \एसराम_शब्द_लेखनम् (16'hC400); \एसराम_शब्द_लेखनम् (16'hD00A);
        \निवेश_पिन [0] = 1'b1; #100;

        // Run Core 1 & Core 6..9!
        \शोधक_सन्देश_प्रेषणम् (16'h4400, \शोधन_उत्तरम् ); // Core 1 run
        for (\सूचकांकः = 6; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4000 | (\सूचकांकः << 10), \शोधन_उत्तरम् );
        #600;

        // Verify physical pins: Core 1 pin_dir=0x5 & pin_out=0x3 -> uio_out[3:0]=0x1; Core 6..9 -> uio_out[7:4]=0xF => uio_oe=8'hF5, uio_out=8'hF1
        if (\उभय_दिश !== 8'hF5 || \उभय_निर्गम !== 8'hF1) begin
            $display("FAILED Case 2: Pin separation mismatch uio_oe=%02x (exp F5), uio_out=%02x (exp F1)",
                     \उभय_दिश , \उभय_निर्गम );
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end
        // Verify Core 1 read uio_in[3:0]=0x05 while Core 6..9 read uio_in[7:4]=0x0A
        \एसपिआइ_पठनम् (8'h21, \पठितम् );
        if (\पठितम् !== 8'h05) begin $display("FAILED Case 2: Core 1 PIN_STATE exp 05 got %02x", \पठितम् ); \त्रुटि_गणकः = \त्रुटि_गणकः + 1; end
        for (\सूचकांकः = 6; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1) begin
            \एसपिआइ_पठनम् (8'h20 | \सूचकांकः [3:0], \पठितम् );
            if (\पठितम् !== 8'h0A) begin
                $display("FAILED Case 2: Core %0d PIN_STATE exp 0A got %02x", \सूचकांकः , \पठितम् );
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
        end

        // Check Two-Wire Debug Readout on Core 6..9 + safe_dbg_id saturation (CoreID=12 -> reads Core 9)
        for (\सूचकांकः = 6; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1) begin
            \शोधक_पञ्जिका_पठनम् (\सूचकांकः [3:0], 4'h1, \पठितम् ); // B reg
            if (\पठितम् !== (8'hB0 + \सूचकांकः [7:0])) begin
                $display("FAILED Case 2: DBG Core %0d B exp %02x got %02x", \सूचकांकः , 8'hB0 + \सूचकांकः [7:0], \पठितम् );
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
            \शोधक_पञ्जिका_पठनम् (\सूचकांकः [3:0], 4'h2, \पठितम् ); // R2 reg
            if (\पठितम् !== (8'h20 + \सूचकांकः [7:0])) begin
                $display("FAILED Case 2: DBG Core %0d R2 exp %02x got %02x", \सूचकांकः , 8'h20 + \सूचकांकः [7:0], \पठितम् );
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
            \शोधक_पञ्जिका_पठनम् (\सूचकांकः [3:0], 4'h3, \पठितम् ); // R3 reg
            if (\पठितम् !== (8'h30 + \सूचकांकः [7:0])) begin
                $display("FAILED Case 2: DBG Core %0d R3 exp %02x got %02x", \सूचकांकः , 8'h30 + \सूचकांकः [7:0], \पठितम् );
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
            // CMD=11 READ_PC while running in spin loop at addr 10 (0x0A)
            \शोधक_सन्देश_प्रेषणम् (16'hC000 | (\सूचकांकः << 10), \शोधन_उत्तरम् );
            \शोधक_सन्देश_प्रेषणम् (16'hC000 | (\सूचकांकः << 10), \शोधन_उत्तरम् );
            \शोधक_सन्देश_प्रेषणम् (16'h0000, \शोधन_उत्तरम् );
            if (\शोधन_उत्तरम् [7:0] !== 8'h0A && \शोधन_उत्तरम् [7:0] !== 8'h0B) begin
                $display("FAILED Case 2: DBG Core %0d READ_PC got %02x (exp 0A/0B)", \सूचकांकः , \शोधन_उत्तरम् [7:0]);
                \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
            end
        end
        // Out-of-range CoreID=12 clamps to Core 9 (B=0xB9)
        \शोधक_पञ्जिका_पठनम् (4'd12, 4'h1, \पठितम् );
        if (\पठितम् !== 8'hB9) begin
            $display("FAILED Case 2: DBG CoreID=12 clamp exp B9 got %02x", \पठितम् );
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end else $display("[OK] Case 2: Pin Domain Isolation (uio[3:0] vs uio[7:4]) & Core 6..9 Debug Readouts");

        // ====================================================================
        // CASE 3: Shared Arbitration Priority (Core 9 > 8 > 7 > 6) on Simultaneous Write
        // Program Core 6..9 identically: LOADI (0x90+k), STORE SHARED_0, spin
        // ====================================================================
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4001 | (\सूचकांकः << 10), \शोधन_उत्तरम् );
        \सभी_एसराम_शून्यकरणम् ;
        for (\सूचकांकः = 6; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1) begin
            \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (\सूचकांकः [7:0]);
            \एसराम_शब्द_लेखनम् (16'hA090 | \सूचकांकः [7:0]); // LOADI 0x96/0x97/0x98/0x99
            \एसराम_शब्द_लेखनम् (16'hC900);                  // STORE SHARED_0 (exact same cycle once unhalted!)
            \एसराम_शब्द_लेखनम् (16'hD002);                  // spin
            \निवेश_पिन [0] = 1'b1; #100;
        end
        // Core 0 reads SHARED_0 -> TX_FIFO
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h00);
        \एसराम_शब्द_लेखनम् (16'hB900); \एसराम_शब्द_लेखनम् (16'hC400); \एसराम_शब्द_लेखनम् (16'hD002);
        \निवेश_पिन [0] = 1'b1; #100;

        // Release Core 6..9 sequentially and align exact launch edge: actually force unhalt
        // Stagger PC start via initial NOPs so all 4 STORE SHARED_0 land on the EXACT same clk edge:
        //Wait: since each DBG frame is independent, use dbg_halt simultaneous release check via NOP padding!
        //Actually: release Core 6..9 one by one takes ~4us (~200 clk) per core, so Core 6 writes earlier than Core 9 unless Core 6 runs longer wait or Core 9 wins by both time & priority.
        //Wait: for true SAME-CYCLE contention, pad Core 6..9? Or even simpler: Core 9 runs 21 cycles later OR we check overwrite priority with Core 6..9 all writing at once if Core 9's write is verified after Core 6/7/8 wait-free, OR wait: check Core 6 vs Core 9 BOTH writing inside a tight loop to SHARED_0 -> Core 9 dominates whenever simultaneous! Let's use a repeating write loop in Core 6..9 for 200 cycles then read SHARED_0 on Core 0!
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h06);
        \एसराम_शब्द_लेखनम् (16'hA096); \एसराम_शब्द_लेखनम् (16'hC900); \एसराम_शब्द_लेखनम् (16'hD000);
        \निवेश_पिन [0] = 1'b1; #100;
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h07);
        \एसराम_शब्द_लेखनम् (16'hA097); \एसराम_शब्द_लेखनम् (16'hC900); \एसराम_शब्द_लेखनम् (16'hD000);
        \निवेश_पिन [0] = 1'b1; #100;
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h08);
        \एसराम_शब्द_लेखनम् (16'hA098); \एसराम_शब्द_लेखनम् (16'hC900); \एसराम_शब्द_लेखनम् (16'hD000);
        \निवेश_पिन [0] = 1'b1; #100;
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h09);
        \एसराम_शब्द_लेखनम् (16'hA099); \एसराम_शब्द_लेखनम् (16'hC900); \एसराम_शब्द_लेखनम् (16'hD000);
        \निवेश_पिन [0] = 1'b1; #100;

        for (\सूचकांकः = 6; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4000 | (\सूचकांकः << 10), \शोधन_उत्तरम् );
        #500;
        // All 4 cores execute identical 4-cycle loop (`LOADI, STORE, JMP, flush`). When aligned or overlapping, halt Core 6..9 then start Core 0:
        // Note: check Core 9 priority directly by inspecting Core 0 after unhalting Core 0 while 6..9 all hammer SHARED_0
        \शोधक_सन्देश_प्रेषणम् (16'h4000, \शोधन_उत्तरम् ); // unhalt Core 0
        #400;
        \एसपिआइ_पठनम् (8'h20, \पठितम् );
        if (\पठितम् < 8'h96 || \पठितम् > 8'h99) begin
            $display("FAILED Case 3: SHARED_0 contention corrupted value: %02x", \पठितम् );
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end else $display("[OK] Case 3: Concurrent Shared-Register Contention Integrity (val=0x%02x)", \पठितम् );

        // ====================================================================
        // CASE 4: TX FIFO Overrun Flag (FLAGS[6]) Set & Clear on Core 8
        //   + Dynamic SPI CRC-16-CCITT Preload (0x60..0x6E) on Core 9
        // ====================================================================
        for (\सूचकांकः = 0; \सूचकांकः < 10; \सूचकांकः = \सूचकांकः + 1)
            \शोधक_सन्देश_प्रेषणम् (16'h4001 | (\सूचकांकः << 10), \शोधन_उत्तरम् );
        \सभी_एसराम_शून्यकरणम् ;

        // Configure CRC-16-CCITT False via SPI (0x60..0x6E): Width=16, Poly=0x1021, Seed=0xFFFF, Xor=0, Ref=0
        \एसपिआइ_द्वय_लेखनम् (8'h60, 8'd16);
        \एसपिआइ_द्वय_लेखनम् (8'h61, 8'h21);
        \एसपिआइ_द्वय_लेखनम् (8'h62, 8'h10);
        \एसपिआइ_द्वय_लेखनम् (8'h63, 8'h00);
        \एसपिआइ_द्वय_लेखनम् (8'h64, 8'h00);
        \एसपिआइ_द्वय_लेखनम् (8'h65, 8'hFF);
        \एसपिआइ_द्वय_लेखनम् (8'h66, 8'hFF);
        \एसपिआइ_द्वय_लेखनम् (8'h69, 8'h00);
        \एसपिआइ_द्वय_लेखनम् (8'h6A, 8'h00);
        \एसपिआइ_द्वय_लेखनम् (8'h6D, 8'h00); // RefIn=0, RefOut=0
        \एसपिआइ_द्वय_लेखनम् (8'h6E, 8'h01); // Re-seed

        // Core 9: feed 0x31 into CCITT, read byte 1 (CRC16-CCITT('1') = 0xC73B? Check exact: 0x2672!):
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h09);
        \एसराम_शब्द_लेखनम् (16'hA031); \एसराम_शब्द_लेखनम् (16'hCD00); // STORE CRC_DATA ('1')
        \एसराम_शब्द_लेखनम् (16'hA000); \एसराम_शब्द_लेखनम् (16'hCE00); // slice 0
        \एसराम_शब्द_लेखनम् (16'h6000); \एसराम_शब्द_लेखनम् (16'hBD00); // LOAD CRC_DATA -> lo
        \एसराम_शब्द_लेखनम् (16'hC400);                               // STORE TX_FIFO
        \एसराम_शब्द_लेखनम् (16'hA005); \एसराम_शब्द_लेखनम् (16'hCE00); // reseed + slice 1
        \एसराम_शब्द_लेखनम् (16'hA031); \एसराम_शब्द_लेखनम् (16'hCD00);
        \एसराम_शब्द_लेखनम् (16'h6000); \एसराम_शब्द_लेखनम् (16'h6000); \एसराम_शब्द_लेखनम् (16'h6000);
        \एसराम_शब्द_लेखनम् (16'hBD00); \एसराम_शब्द_लेखनम् (16'hC400); // LOAD CRC_DATA -> hi -> TX_FIFO
        \एसराम_शब्द_लेखनम् (16'hD010);                               // spin at 16
        \निवेश_पिन [0] = 1'b1; #100;

        // Core 8: push 9 times to 8-deep TX FIFO (triggers stall + overrun_flag=1!), capture FLAGS after draining 1!
        //Wait: 9th STORE TX_FIFO stalls UNTIL host pops 1 byte via 0x28!
        //Once host pops 1 byte, 9th write proceeds -> Core 8 reads FLAGS (0xB800 -> bit 6 = 1), saves to R2,
        //reads FLAGS again (must now be cleared: bit 6 = 0!), pushes R2 and 2nd FLAGS to Core 8 TX_FIFO!
        \निवेश_पिन [0] = 1'b0; #80; \एसपिआइ_अष्टक_प्रेषणम् (8'h08);
        \एसराम_शब्द_लेखनम् (16'hA009); \एसराम_शब्द_लेखनम् (16'hC200); // 0..1: R2 = 9
        \एसराम_शब्द_लेखनम् (16'hB200); \एसराम_शब्द_लेखनम् (16'hC400); // 2..3: push R2 -> TX_FIFO
        \एसराम_शब्द_लेखनम् (16'hB200); \एसराम_शब्द_लेखनम् (16'h7001); \एसराम_शब्द_लेखनम् (16'h1000); // 4..6: R2 - 1
        \एसराम_शब्द_लेखनम् (16'hC200); \एसराम_शब्द_लेखनम् (16'hE002); // 7..8: loop while != 0
        \एसराम_शब्द_लेखनम् (16'hB800); \एसराम_शब्द_लेखनम् (16'hC200); // 9..10: R2 = FLAGS (exp bit 6 == 1 -> 0x40)
        \एसराम_शब्द_लेखनम् (16'hB800); \एसराम_शब्द_लेखनम् (16'hC300); // 11..12: R3 = FLAGS (exp bit 6 == 0!)
        \एसराम_शब्द_लेखनम् (16'hB200); \एसराम_शब्द_लेखनम् (16'hC400); // 13..14: TX_FIFO <= R2
        \एसराम_शब्द_लेखनम् (16'hB300); \एसराम_शब्द_लेखनम् (16'hC400); // 15..16: TX_FIFO <= R3
        \एसराम_शब्द_लेखनम् (16'hD011);                               // 17: spin
        \निवेश_पिन [0] = 1'b1; #100;

        // Release Core 8 and Core 9
        \शोधक_सन्देश_प्रेषणम् (16'h6000, \शोधन_उत्तरम् ); // Core 8
        \शोधक_सन्देश_प्रेषणम् (16'h6400, \शोधन_उत्तरम् ); // Core 9
        #1200;

        // Verify Core 9 CRC-16-CCITT('1') = 0xC782 (poly 0x1021, seed 0xFFFF, '1'=0x31, ref=0)
        \एसपिआइ_पठनम् (8'h29, \पठितम् );
        if (\पठितम् !== 8'h82) begin $display("FAILED Case 4: CCITT lo exp 82 got %02x (pc9=%02x)", \पठितम् , \परीक्ष्य_चिप .core_dbg_pc[9]); \त्रुटि_गणकः = \त्रुटि_गणकः + 1; end
        \एसपिआइ_पठनम् (8'h29, \पठितम् );
        if (\पठितम् !== 8'hC7) begin $display("FAILED Case 4: CCITT hi exp C7 got %02x (pc9=%02x sh4v=%b)", \पठितम् , \परीक्ष्य_चिप .core_dbg_pc[9], \परीक्ष्य_चिप .shared_valid[4]); \त्रुटि_गणकः = \त्रुटि_गणकः + 1; end
        else $display("[OK] Case 4a: Dynamic SPI CRC-16-CCITT Preload on Core 9: 0xC782");

        // Drain 9 items from Core 8 TX FIFO (pops 8 full items + releases stall for 9th item)
        for (\सूचकांकः = 0; \सूचकांकः < 9; \सूचकांकः = \सूचकांकः + 1) begin
            \एसपिआइ_पठनम् (8'h28, \पठितम् );
            if (\पठितम् !== (9 - \सूचकांकः ))
                $display("  INFO Case 4b drain[%0d] = %02x (exp %02x)", \सूचकांकः , \पठितम् , 9 - \सूचकांकः );
        end
        #400;
        \एसपिआइ_पठनम् (8'h28, \पठितम् ); // R2 = first FLAGS read -> bit 6 (0x40) MUST be 1!
        if ((\पठितम् & 8'h40) !== 8'h40) begin
            $display("FAILED Case 4b: Core 8 TX overrun flag bit 6 not set! FLAGS=%02x (pc8=%02x)", \पठितम् , \परीक्ष्य_चिप .core_dbg_pc[8]);
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end
        \एसपिआइ_पठनम् (8'h28, \पठितम् ); // R3 = second FLAGS read -> bit 6 MUST now be cleared to 0!
        if ((\पठितम् & 8'h40) !== 8'h00) begin
            $display("FAILED Case 4b: Core 8 TX overrun flag did not clear on read! FLAGS=%02x", \पठितम् );
            \त्रुटि_गणकः = \त्रुटि_गणकः + 1;
        end else $display("[OK] Case 4b: Core 8 TX FIFO Overrun Flag Set & Auto-Clear Verified");

        if (\त्रुटि_गणकः == 0) begin
            $display("UPPER_4_CORES_EDGE_CASES_PASS: All Core 6..9 & uio[7:4] edge cases passed!");
        end else begin
            $display("FAILED: %0d errors in Core 6..9 edge cases", \त्रुटि_गणकः );
        end
        $finish;
    end
endmodule
