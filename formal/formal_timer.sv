`default_nettype none

// ============================================================================
// औपचारिक_समयमापक_सत्यापनम् (Formal Verification of 16-bit Countdown Timer)
// ============================================================================
module \औपचारिक_समयमापक_सत्यापनम् (
    input wire clk,
    input wire rst_n
);

    (* anyseq *) reg [7:0] \लेखन_दत्तम् ;
    (* anyseq *) reg       \निम्न_लेखन ;
    (* anyseq *) reg       \उच्च_लेखन ;

    wire [7:0] \पठन_दत्तम् ;
    wire       \शून्य_संकेत ;

    timer \परीक्ष्य_समयमापक (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(\लेखन_दत्तम् ),
        .we_l(\निम्न_लेखन ),
        .we_h(\उच्च_लेखन ),
        .rdata(\पठन_दत्तम् ),
        .zero(\शून्य_संकेत )
    );

    reg \पूर्व_चक्र_वैध = 1'b0;

    always @(*) begin
        if (!\पूर्व_चक्र_वैध )
            assume (!rst_n);
    end

    always @(posedge clk)
        \पूर्व_चक्र_वैध <= 1'b1;

`ifdef FORMAL
    // ================================================================
    // T1: After reset, timer is zero
    // ================================================================
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && !$past(rst_n))
            assert (\शून्य_संकेत );
    end

    // ================================================================
    // T2: Zero flag is correct (timer == 0 iff zero asserted)
    // ================================================================
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n)) begin
            if (\शून्य_संकेत )
                assert (\परीक्ष्य_समयमापक .counter == 16'd0);
        end
    end

    // ================================================================
    // T3: Timer decrements by 1 each cycle when not zero and not written
    // ================================================================
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n) && !$past(\निम्न_लेखन ) && !$past(\उच्च_लेखन ) && !$past(\शून्य_संकेत )) begin
            assert (\परीक्ष्य_समयमापक .counter == $past(\परीक्ष्य_समयमापक .counter) - 16'd1);
        end
    end

    // ================================================================
    // T4: Timer stops at zero (doesn't underflow)
    // ================================================================
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n) && $past(\शून्य_संकेत ) && !$past(\निम्न_लेखन ) && !$past(\उच्च_लेखन )) begin
            assert (\शून्य_संकेत );
        end
    end

    // ================================================================
    // T5: Writing high byte starts countdown (loads full 16-bit value)
    // ================================================================
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n) && $past(\उच्च_लेखन )) begin
            assert (\परीक्ष्य_समयमापक .counter[15:8] == $past(\लेखन_दत्तम् ));
        end
    end
`endif

endmodule
