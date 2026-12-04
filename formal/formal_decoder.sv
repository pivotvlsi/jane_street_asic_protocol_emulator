`default_nettype none

module \औपचारिक_विकोडक_सत्यापनम् (
    input wire clk,
    input wire rst_n
);

    (* anyseq *) reg [3:0] \संकेतांक ;

    wire \शाखा_संकेत ;

    decoder \परीक्ष्य_विकोदक (
        .opcode(\संकेतांक ),
        .is_jump(\शाखा_संकेत )
    );

`ifdef FORMAL
    // D1: Opcodes 0x0–0xC are not jumps
    always @(*) begin
        if (\संकेतांक < 4'hD)
            assert (!\शाखा_संकेत );
    end

    // D2: Opcodes 0xD–0xF are jumps
    always @(*) begin
        if (\संकेतांक >= 4'hD)
            assert (\शाखा_संकेत );
    end

    // D3: is_jump is strictly boolean
    always @(*) begin
        assert (\शाखा_संकेत == 1'b0 || \शाखा_संकेत == 1'b1);
    end
`endif

endmodule
