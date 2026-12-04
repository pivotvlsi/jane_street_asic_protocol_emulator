`default_nettype none

module \औपचारिक_नलिका_सत्यापनम् (
    input wire clk,
    input wire rst_n
);

    (* anyseq *) reg [7:0] \लेखन_दत्तम् ;
    (* anyseq *) reg       \लेखन_संकेत ;
    (* anyseq *) reg       \पठन_संकेत ;

    wire [7:0] \पठन_दत्तम् ;
    wire       \रिक्त_संकेत ;
    wire       \पूर्ण_संकेत ;
    wire [4:0] \नलिका_गणना ;

    fifo #(.DEPTH(8)) \परीक्ष्य_नलिका (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(\लेखन_दत्तम् ),
        .we(\लेखन_संकेत ),
        .rdata(\पठन_दत्तम् ),
        .re(\पठन_संकेत ),
        .empty(\रिक्त_संकेत ),
        .full(\पूर्ण_संकेत )
        , .\नलिका_गणना (\नलिका_गणना )
    );

    reg \पूर्व_चक्र_वैध = 1'b0;

    always @(*) begin
        if (!\पूर्व_चक्र_वैध )
            assume (!rst_n);
    end

    always @(posedge clk)
        \पूर्व_चक्र_वैध <= 1'b1;

`ifdef FORMAL
    // F1: After reset, FIFO is empty
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && !$past(rst_n)) begin
            assert (\रिक्त_संकेत );
            assert (!\पूर्ण_संकेत );
            assert (\नलिका_गणना == 5'd0);
        end
    end

    // F2: Empty flag correctness
    always @(*) begin
        assert (\रिक्त_संकेत == (\नलिका_गणना == 5'd0));
    end

    // F3: Full flag correctness
    always @(*) begin
        assert (\पूर्ण_संकेत == (\नलिका_गणना == 5'd8));
    end

    // F4: Count never exceeds DEPTH
    always @(*) begin
        assert (\नलिका_गणना <= 5'd8);
    end

    // F5: Write when not full increments count
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n) && $past(\लेखन_संकेत ) && !$past(\पूर्ण_संकेत ) && !$past(\पठन_संकेत )) begin
            assert (\नलिका_गणना == $past(\नलिका_गणना ) + 5'd1);
        end
    end

    // F6: Read when not empty decrements count
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n) && $past(\पठन_संकेत ) && !$past(\रिक्त_संकेत ) && !$past(\लेखन_संकेत )) begin
            assert (\नलिका_गणना == $past(\नलिका_गणना ) - 5'd1);
        end
    end

    // F7: Simultaneous read+write preserves count
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n) && $past(\लेखन_संकेत ) && !$past(\पूर्ण_संकेत ) && $past(\पठन_संकेत ) && !$past(\रिक्त_संकेत )) begin
            assert (\नलिका_गणना == $past(\नलिका_गणना ));
        end
    end

    // F8: Write to full is ignored (count stays at DEPTH)
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n) && $past(\लेखन_संकेत ) && $past(\पूर्ण_संकेत ) && !$past(\पठन_संकेत )) begin
            assert (\नलिका_गणना == 5'd8);
        end
    end

    // F9: Read from empty is ignored (count stays at 0)
    always @(posedge clk) begin
        if (\पूर्व_चक्र_वैध && $past(rst_n) && $past(\पठन_संकेत ) && $past(\रिक्त_संकेत ) && !$past(\लेखन_संकेत )) begin
            assert (\नलिका_गणना == 5'd0);
        end
    end

    // F10: Data integrity — write then read returns same value
    reg [7:0] \सत्यापन_दत्तम् = 8'd0;
    reg       \सत्यापन_वैध = 1'b0;

    always @(posedge clk) begin
        if (!rst_n) begin
            \सत्यापन_वैध <= 1'b0;
        end else if (\लेखन_संकेत && !\पूर्ण_संकेत && \रिक्त_संकेत ) begin
            \सत्यापन_दत्तम् <= \लेखन_दत्तम् ;
            \सत्यापन_वैध <= 1'b1;
        end else if (\पठन_संकेत && !\रिक्त_संकेत && \सत्यापन_वैध ) begin
            assert (\पठन_दत्तम् == \सत्यापन_दत्तम् );
            \सत्यापन_वैध <= 1'b0;
        end
    end
`endif

endmodule
