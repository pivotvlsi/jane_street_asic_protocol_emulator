`default_nettype none

// ============================================================================
// SPI Slave Loader & FIFO Router (10-Core Unified SRAM Edition)
// Command Byte:
//   0x00..0x09 : Write 16-bit instructions to Core 0..9 SRAM (MSB then LSB)
//   0x10..0x19 : Write 8-bit byte to Core 0..9 RX_FIFO
//   0x20..0x29 : Read  8-bit byte from Core 0..9 TX_FIFO
//   0x60..0x6F : Configure Universal CRC-32 Engine
// ============================================================================
module spi_slave (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        spi_cs,
    input  wire        spi_sclk,
    input  wire        spi_mosi,
    output reg         spi_miso,

    // Shared SRAM write bus (addressed to target core via sram_we[9:0])
    output reg  [7:0]  sram_waddr,
    output reg  [15:0] sram_wdata,
    output reg  [9:0]  sram_we,

    // Per-core RX/TX FIFO interfaces (packed buses for 10 cores)
    output reg  [7:0]  rx_fifo_wdata,
    output reg  [9:0]  rx_fifo_we,
    input  wire [79:0] tx_fifo_rdata_flat,
    output reg  [9:0]  tx_fifo_re,

    // Universal CRC Configuration Interface
    output reg         chakriya_vinyasa_lekhana,
    output reg  [3:0]  chakriya_vinyasa_panjika,
    output reg  [7:0]  chakriya_vinyasa_datta
);

    reg sclk_sync1, sclk_sync2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sclk_sync1 <= 1'b0;
            sclk_sync2 <= 1'b0;
        end else begin
            sclk_sync1 <= spi_sclk;
            sclk_sync2 <= sclk_sync1;
        end
    end
    wire sclk_rise = (sclk_sync1 && !sclk_sync2);
    wire sclk_fall = (!sclk_sync1 && sclk_sync2);

    reg [7:0] shift_reg;
    reg [7:0] out_shift_reg;
    reg [2:0] bit_cnt;
    reg [7:0] cmd_byte;
    reg       is_cmd_phase;
    reg [7:0] inst_high_byte;
    reg       is_inst_low;

    // Stage 1: Registered command decode (cuts cmd_byte fanout & comb depth)
    reg       dec_sram_wr;
    reg       dec_rx_wr;
    reg       dec_tx_rd;
    reg       dec_crc_wr;
    reg [9:0] dec_core_onehot;
    reg       tx_bit0_ready;

    wire [7:0] cur_rx_byte = {shift_reg[6:0], spi_mosi};
    wire       cur_core_ok = (cur_rx_byte[3:0] <= 4'd9);
    wire [9:0] cur_onehot  = cur_core_ok ? (10'd1 << cur_rx_byte[3:0]) : 10'd0;

    // Pre-selected TX byte using one-hot mask (replaces variable index mux)
    wire [7:0] tx_selected_byte =
        ({8{dec_core_onehot[0]}} & tx_fifo_rdata_flat[7:0])   |
        ({8{dec_core_onehot[1]}} & tx_fifo_rdata_flat[15:8])  |
        ({8{dec_core_onehot[2]}} & tx_fifo_rdata_flat[23:16]) |
        ({8{dec_core_onehot[3]}} & tx_fifo_rdata_flat[31:24]) |
        ({8{dec_core_onehot[4]}} & tx_fifo_rdata_flat[39:32]) |
        ({8{dec_core_onehot[5]}} & tx_fifo_rdata_flat[47:40]) |
        ({8{dec_core_onehot[6]}} & tx_fifo_rdata_flat[55:48]) |
        ({8{dec_core_onehot[7]}} & tx_fifo_rdata_flat[63:56]) |
        ({8{dec_core_onehot[8]}} & tx_fifo_rdata_flat[71:64]) |
        ({8{dec_core_onehot[9]}} & tx_fifo_rdata_flat[79:72]);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            shift_reg <= 8'd0;
            out_shift_reg <= 8'd0;
            bit_cnt <= 3'd0;
            cmd_byte <= 8'd0;
            is_cmd_phase <= 1'b1;
            inst_high_byte <= 8'd0;
            is_inst_low <= 1'b0;
            dec_sram_wr <= 1'b0;
            dec_rx_wr <= 1'b0;
            dec_tx_rd <= 1'b0;
            dec_crc_wr <= 1'b0;
            dec_core_onehot <= 10'd0;
            tx_bit0_ready <= 1'b0;
            spi_miso <= 1'b0;
            sram_waddr <= 8'd0;
            sram_wdata <= 16'd0;
            sram_we <= 10'd0;
            rx_fifo_wdata <= 8'd0;
            rx_fifo_we <= 10'd0;
            tx_fifo_re <= 10'd0;
            chakriya_vinyasa_lekhana <= 1'b0;
            chakriya_vinyasa_panjika <= 4'd0;
            chakriya_vinyasa_datta <= 8'd0;
        end else begin
            sram_we <= 10'd0;
            rx_fifo_we <= 10'd0;
            tx_fifo_re <= 10'd0;
            chakriya_vinyasa_lekhana <= 1'b0;

            if (spi_cs) begin
                is_cmd_phase <= 1'b1;
                bit_cnt <= 3'd0;
                is_inst_low <= 1'b0;
                dec_sram_wr <= 1'b0;
                dec_rx_wr <= 1'b0;
                dec_tx_rd <= 1'b0;
                dec_crc_wr <= 1'b0;
                dec_core_onehot <= 10'd0;
                tx_bit0_ready <= 1'b0;
            end else begin
                if (sclk_rise) begin
                    shift_reg <= cur_rx_byte;
                    bit_cnt <= bit_cnt + 3'd1;

                    if (bit_cnt == 3'd7) begin
                        if (is_cmd_phase) begin
                            cmd_byte <= cur_rx_byte;
                            is_cmd_phase <= 1'b0;
                            is_inst_low <= 1'b0;
                            sram_waddr <= 8'hFF; // Increments to 0x00 on first word write
                            dec_sram_wr <= (cur_rx_byte[7:4] == 4'h0) && cur_core_ok;
                            dec_rx_wr   <= (cur_rx_byte[7:4] == 4'h1) && cur_core_ok;
                            dec_tx_rd   <= (cur_rx_byte[7:4] == 4'h2) && cur_core_ok;
                            dec_crc_wr  <= (cur_rx_byte[7:4] == 4'h6);
                            dec_core_onehot <= cur_onehot;
                            tx_bit0_ready <= (cur_rx_byte[7:4] == 4'h2) && cur_core_ok;
                        end else begin
                            tx_bit0_ready <= dec_tx_rd;
                            if (dec_sram_wr) begin
                                // 16-bit SRAM instruction write (MSB then LSB)
                                if (!is_inst_low) begin
                                    inst_high_byte <= cur_rx_byte;
                                    is_inst_low <= 1'b1;
                                end else begin
                                    sram_wdata <= {inst_high_byte, cur_rx_byte};
                                    sram_waddr <= sram_waddr + 8'd1;
                                    sram_we <= dec_core_onehot;
                                    is_inst_low <= 1'b0;
                                end
                            end else if (dec_rx_wr) begin
                                rx_fifo_wdata <= cur_rx_byte;
                                rx_fifo_we <= dec_core_onehot;
                            end else if (dec_crc_wr) begin
                                chakriya_vinyasa_lekhana <= 1'b1;
                                chakriya_vinyasa_panjika <= cmd_byte[3:0];
                                chakriya_vinyasa_datta   <= cur_rx_byte;
                            end
                        end
                    end else begin
                        tx_bit0_ready <= 1'b0;
                    end
                end

                if (sclk_fall && !is_cmd_phase && dec_tx_rd) begin
                    if (tx_bit0_ready) begin
                        out_shift_reg <= {tx_selected_byte[6:0], 1'b0};
                        spi_miso <= tx_selected_byte[7];
                        tx_fifo_re <= dec_core_onehot;
                    end else begin
                        spi_miso <= out_shift_reg[7];
                        out_shift_reg <= {out_shift_reg[6:0], 1'b0};
                    end
                end
            end
        end
    end

endmodule
