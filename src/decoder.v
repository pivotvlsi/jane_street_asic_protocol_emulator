`default_nettype none

module decoder (
    input  wire [3:0] opcode,
    output wire       is_jump
);
    // Unified 16-bit instruction: every instruction is 1 word
    assign is_jump = (opcode >= 4'hD);
endmodule
