`default_nettype none
`timescale 1ns/1ps

// Behavioral simulation model for IHP RM_IHPSG13_1P_256x16_c2_bm_bist (256x16 1P SRAM)
module RM_IHPSG13_1P_256x16_c2_bm_bist (
    input  wire        A_CLK,
    input  wire        A_MEN,
    input  wire        A_WEN,
    input  wire        A_REN,
    input  wire [7:0]  A_ADDR,
    input  wire [15:0] A_DIN,
    input  wire        A_DLY,
    output reg  [15:0] A_DOUT,
    input  wire [15:0] A_BM,
    input  wire        A_BIST_CLK,
    input  wire        A_BIST_EN,
    input  wire        A_BIST_MEN,
    input  wire        A_BIST_WEN,
    input  wire        A_BIST_REN,
    input  wire [7:0]  A_BIST_ADDR,
    input  wire [15:0] A_BIST_DIN,
    input  wire [15:0] A_BIST_BM
);
    reg [15:0] mem [0:255];
    integer i;

    always @(posedge A_CLK) begin
        if (A_MEN) begin
            if (A_WEN) begin
                for (i = 0; i < 16; i = i + 1) begin
                    if (A_BM[i]) mem[A_ADDR][i] <= A_DIN[i];
                end
            end else if (A_REN) begin
                A_DOUT <= mem[A_ADDR];
            end
        end
    end
endmodule
