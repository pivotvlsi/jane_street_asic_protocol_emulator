`default_nettype none
`timescale 1ns/1ps

// ============================================================================
// dvitantri_shodhana (Two-Wire Debug Controller - 10-Core Edition)
// 16-bit serial frame:
//   [15:14] = Command (00=NOP, 01=HALT/RESUME, 10=READ_REG, 11=READ_PC)
//   [13:10] = Core ID (0..9)
//   [9:6]   = Register Address (0..15)
//   [0]     = Halt(1) / Resume(0)
// ============================================================================
module dvitantri_shodhana (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        shodhana_ghatika,
    input  wire        shodhana_nivesha,
    output reg         shodhana_nirgama,

    output reg  [9:0]  virama_sanketa,      // dbg_halt[9:0]
    output reg  [3:0]  sansadhaka_kramanka, // Target Core ID (0..9)
    output reg  [3:0]  panjika_sanketa,     // Target Register Address (0..15)

    input  wire [7:0]  sanchayaka_datta,
    input  wire [7:0]  sahayaka_datta,
    input  wire [7:0]  dhvaja_datta,
    input  wire [7:0]  ganaka_sanketa_0,    // 8-bit PC
    input  wire [7:0]  samanya_panjika,
    input  wire [7:0]  pin_disha_datta,
    input  wire [7:0]  pin_nirgama_datta
);

    reg ghatika_samakalika_1, ghatika_samakalika_2;
    reg nivesha_samakalika_1, nivesha_samakalika_2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ghatika_samakalika_1 <= 1'b0;
            ghatika_samakalika_2 <= 1'b0;
            nivesha_samakalika_1 <= 1'b0;
            nivesha_samakalika_2 <= 1'b0;
        end else begin
            ghatika_samakalika_1 <= shodhana_ghatika;
            ghatika_samakalika_2 <= ghatika_samakalika_1;
            nivesha_samakalika_1 <= shodhana_nivesha;
            nivesha_samakalika_2 <= nivesha_samakalika_1;
        end
    end

    wire ghatika_aroha   = (ghatika_samakalika_1 && !ghatika_samakalika_2);
    wire ghatika_avaroha = (!ghatika_samakalika_1 && ghatika_samakalika_2);

    reg [15:0] adesha_panjika;
    reg [4:0]  ganana_anka;
    reg [15:0] nirgama_panjika;

    reg [15:0] shodhana_parinama;
    always @(*) begin
        case (panjika_sanketa)
            4'h0: shodhana_parinama = {8'h00, sanchayaka_datta};
            4'h1: shodhana_parinama = {8'h00, sahayaka_datta};
            4'h8: shodhana_parinama = {8'h00, dhvaja_datta};
            4'hE: shodhana_parinama = {8'h00, pin_disha_datta};
            4'hF: shodhana_parinama = {8'h00, pin_nirgama_datta};
            default: begin
                if (adesha_panjika[15:14] == 2'b11)
                    shodhana_parinama = {8'h00, ganaka_sanketa_0};
                else
                    shodhana_parinama = {8'h00, samanya_panjika};
            end
        endcase
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            virama_sanketa      <= 10'b0000000000;
            sansadhaka_kramanka <= 4'd0;
            panjika_sanketa     <= 4'h0;
            adesha_panjika      <= 16'h0000;
            nirgama_panjika     <= 16'h0000;
            ganana_anka         <= 5'd0;
            shodhana_nirgama    <= 1'b0;
        end else begin
            if (ghatika_aroha) begin
                adesha_panjika <= {adesha_panjika[14:0], nivesha_samakalika_2};
                ganana_anka    <= ganana_anka + 1;

                if (ganana_anka == 5'd15) begin
                    ganana_anka <= 5'd0;
                    case (adesha_panjika[14:13])
                        2'b01: begin
                            // Halt/Resume: [12:9] = Core ID (0..9), LSB = nivesha_samakalika_2
                            if (adesha_panjika[12:9] <= 4'd9) begin
                                virama_sanketa[adesha_panjika[12:9]] <= nivesha_samakalika_2;
                            end
                            nirgama_panjika <= {6'h0, virama_sanketa};
                        end
                        2'b10: begin
                            sansadhaka_kramanka <= adesha_panjika[12:9];
                            panjika_sanketa     <= adesha_panjika[8:5];
                            nirgama_panjika     <= shodhana_parinama;
                        end
                        2'b11: begin
                            sansadhaka_kramanka <= adesha_panjika[12:9];
                            nirgama_panjika     <= {8'h00, ganaka_sanketa_0};
                        end
                        default: begin
                            nirgama_panjika <= 16'hAAAA;
                        end
                    endcase
                end
            end else if (ghatika_avaroha) begin
                shodhana_nirgama <= nirgama_panjika[15];
                nirgama_panjika  <= {nirgama_panjika[14:0], 1'b0};
            end
        end
    end

endmodule
