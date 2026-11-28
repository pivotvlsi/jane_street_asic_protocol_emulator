`default_nettype none
`timescale 1ns/1ps

// ============================================================================
// 10-Core Pipelined Protocol Emulator ASIC (v2 SRAM Edition)
// 10 x 2-stage pipelined accumulator cores + 10 x RM_IHPSG13_1P_256x16 SRAMs
// + 20 x 8-byte FIFOs + Universal CRC-32 + Two-Wire Debugger (10 cores)
// ============================================================================
module tt_um_protocol_emulator (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);

    localparam NUM_CORES = 10;

    wire spi_cs   = ui_in[0];
    wire spi_sclk = ui_in[1];
    wire spi_mosi = ui_in[2];
    wire spi_miso;
    assign uo_out[0] = spi_miso;

    wire dbg_sclk = ui_in[3];
    wire dbg_din  = ui_in[2];
    wire dbg_dout;
    assign uo_out[7] = dbg_dout;

    wire _unused_ui_inputs = &{ui_in[7:4], ena, 1'b0};

    // ------------------------------------------------------------------------
    // Punahsthapana Vriksha (2-Stage Reset Synchronizer: 11 kept 2nd-stage FFs)
    // ------------------------------------------------------------------------
    reg punahsthapana_samakalana_prathama;
    (* keep = "true" *) reg rst_n_paridhi;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            punahsthapana_samakalana_prathama <= 1'b0;
            rst_n_paridhi                     <= 1'b0;
        end else begin
            punahsthapana_samakalana_prathama <= 1'b1;
            rst_n_paridhi                     <= punahsthapana_samakalana_prathama;
        end
    end

    // ------------------------------------------------------------------------
    // SPI Slave Loader & Router (10 Cores)
    // ------------------------------------------------------------------------
    wire [7:0]  sram_waddr;
    wire [15:0] sram_wdata;
    wire [9:0]  sram_we;
    wire [7:0]  rx_fifo_wdata;
    wire [9:0]  rx_fifo_we;
    wire [79:0] tx_fifo_rdata_flat;
    wire [9:0]  tx_fifo_re;
    wire        spi_crc_we;
    wire [3:0]  spi_crc_addr;
    wire [7:0]  spi_crc_wdata;

    spi_slave spi_inst (
        .clk(clk), .rst_n(rst_n_paridhi),
        .spi_cs(spi_cs), .spi_sclk(spi_sclk), .spi_mosi(spi_mosi), .spi_miso(spi_miso),
        .sram_waddr(sram_waddr), .sram_wdata(sram_wdata), .sram_we(sram_we),
        .rx_fifo_wdata(rx_fifo_wdata), .rx_fifo_we(rx_fifo_we),
        .tx_fifo_rdata_flat(tx_fifo_rdata_flat), .tx_fifo_re(tx_fifo_re),
        .chakriya_vinyasa_lekhana(spi_crc_we),
        .chakriya_vinyasa_panjika(spi_crc_addr),
        .chakriya_vinyasa_datta(spi_crc_wdata)
    );

    // ------------------------------------------------------------------------
    // Per-Core Buses (10 Cores)
    // ------------------------------------------------------------------------
    wire [9:0] dbg_halt;
    wire [3:0] dbg_core_id;
    wire [3:0] dbg_reg_addr;

    wire [3:0] core_pin_out    [0:9];
    wire [3:0] core_pin_dir    [0:9];
    wire [3:0] core_mem_addr   [0:9];
    wire [7:0] core_mem_wdata  [0:9];
    wire [9:0] core_mem_we;
    wire [9:0] core_mem_re;
    wire [9:0] core_rx_empty;
    wire [9:0] core_tx_empty;
    wire [9:0] core_tx_overrun_vec;
    wire [7:0] core_dbg_acc    [0:9];
    wire [7:0] core_dbg_b      [0:9];
    wire [7:0] core_dbg_flags  [0:9];
    wire [7:0] core_dbg_r      [0:9];
    wire [7:0] core_dbg_pc     [0:9];

    // ------------------------------------------------------------------------
    // Universal CRC-32 Accelerator (0xD / 0xE)
    // ------------------------------------------------------------------------
    reg        crc_feed_we;
    reg [7:0]  crc_feed_data;
    reg        crc_ctrl_we;
    reg [7:0]  crc_ctrl_data;
    integer idx;

    always @(*) begin
        crc_feed_we   = 1'b0;
        crc_feed_data = 8'h00;
        crc_ctrl_we   = 1'b0;
        crc_ctrl_data = 8'h00;
        for (idx = 9; idx >= 0; idx = idx - 1) begin
            if (core_mem_we[idx] && core_mem_addr[idx] == 4'hD) begin
                crc_feed_we   = 1'b1;
                crc_feed_data = core_mem_wdata[idx];
            end
            if (core_mem_we[idx] && core_mem_addr[idx] == 4'hE) begin
                crc_ctrl_we   = 1'b1;
                crc_ctrl_data = core_mem_wdata[idx];
            end
        end
    end

    reg [1:0] crc_slice_sel;
    wire crc_reseed_cmd = crc_ctrl_we && crc_ctrl_data[2];
    always @(posedge clk or negedge rst_n_paridhi) begin
        if (!rst_n_paridhi) crc_slice_sel <= 2'b00;
        else if (crc_ctrl_we) crc_slice_sel <= crc_ctrl_data[1:0];
    end

    wire [7:0] crc_result_byte;
    sarvatrika_chakriya_punaravritti crc_inst (
        .clk(clk), .rst_n(rst_n_paridhi),
        .vinyasa_lekhana_sanketa(spi_crc_we),
        .vinyasa_panjika_sanketa(spi_crc_addr),
        .vinyasa_datta_nivesha(spi_crc_wdata),
        .pravishti_datta_nivesha(crc_feed_data),
        .pravishti_lekhana_sanketa(crc_feed_we),
        .punahprarambha_adesha(crc_reseed_cmd),
        .nirgama_bhaga_sanketa(crc_slice_sel),
        .nirgama_shesha_datta(crc_result_byte)
    );

    // ------------------------------------------------------------------------
    // Shared Pipeline Registers (SHARED_0..5 at 0x9..0xE)
    // Priority: Core 9 > ... > Core 0
    // ------------------------------------------------------------------------
    reg [7:0] shared_reg   [0:5];
    reg [5:0] shared_valid;
    integer s_idx, c_idx;

    always @(posedge clk or negedge rst_n_paridhi) begin
        if (!rst_n_paridhi) begin
            shared_valid <= 6'b000000;
            for (s_idx = 0; s_idx < 6; s_idx = s_idx + 1)
                shared_reg[s_idx] <= 8'h00;
        end else begin
            for (s_idx = 0; s_idx < 6; s_idx = s_idx + 1) begin
                for (c_idx = 0; c_idx < 10; c_idx = c_idx + 1) begin
                    if (core_mem_re[c_idx] && core_mem_addr[c_idx] == (4'h9 + s_idx[3:0]) && shared_valid[s_idx])
                        shared_valid[s_idx] <= 1'b0;
                end
                for (c_idx = 0; c_idx < 10; c_idx = c_idx + 1) begin
                    if (core_mem_we[c_idx] && core_mem_addr[c_idx] == (4'h9 + s_idx[3:0])) begin
                        shared_reg[s_idx]   <= core_mem_wdata[c_idx];
                        shared_valid[s_idx] <= 1'b1;
                    end
                end
            end
        end
    end

    // ------------------------------------------------------------------------
    // Flat SRAM Buses & 10 Generated Core + FIFO + Timer Subsystems
    // ------------------------------------------------------------------------
    wire        sram_men_bus  [0:9];
    wire        sram_wr_bus   [0:9];
    wire        sram_ren_bus  [0:9];
    wire [7:0]  sram_addr_bus [0:9];
    wire [15:0] sram_dout_bus [0:9];

    genvar k;
    generate
        for (k = 0; k < NUM_CORES; k = k + 1) begin : core_gen
            (* keep = "true" *) reg rst_n_k;
            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) rst_n_k <= 1'b0;
                else        rst_n_k <= punahsthapana_samakalana_prathama;
            end
            wire core_run = ~dbg_halt[k];

            wire [7:0]  pc_fetch;
            wire        inst_ren;
            wire [15:0] inst_word = sram_dout_bus[k];

            wire sram_wr   = sram_we[k];
            assign sram_wr_bus[k]   = sram_wr;
            assign sram_men_bus[k]  = sram_wr || inst_ren;
            assign sram_ren_bus[k]  = ~sram_wr && inst_ren;
            assign sram_addr_bus[k] = sram_wr ? sram_waddr : pc_fetch;

            wire [7:0] rx_rdata;
            wire       rx_full;
            wire       rx_re = (core_mem_addr[k] == 4'h5) && core_mem_re[k] && !core_rx_empty[k];
            fifo rx_f (
                .clk(clk), .rst_n(rst_n_k),
                .wdata(rx_fifo_wdata), .we(rx_fifo_we[k]),
                .rdata(rx_rdata), .re(rx_re),
                .empty(core_rx_empty[k]), .full(rx_full)
            );

            wire [7:0] tx_rdata;
            wire       tx_full;
            wire       tx_we = (core_mem_addr[k] == 4'h4) && core_mem_we[k] && !tx_full;
            assign tx_fifo_rdata_flat[(k*8) +: 8] = tx_rdata;
            fifo tx_f (
                .clk(clk), .rst_n(rst_n_k),
                .wdata(core_mem_wdata[k]), .we(tx_we),
                .rdata(tx_rdata), .re(tx_fifo_re[k]),
                .empty(core_tx_empty[k]), .full(tx_full)
            );

            wire [7:0] timer_rdata;
            wire       timer_zero;
            timer tmr (
                .clk(clk), .rst_n(rst_n_k),
                .wdata(core_mem_wdata[k]),
                .we_l(core_mem_addr[k] == 4'h7 && core_mem_we[k]),
                .we_h(core_mem_addr[k] == 4'h8 && core_mem_we[k]),
                .rdata_l(timer_rdata), .is_zero(timer_zero)
            );

            reg [7:0] mem_rdata_k;
            always @(*) begin
                mem_rdata_k = 8'h00;
                case (core_mem_addr[k])
                    4'h5: mem_rdata_k = core_rx_empty[k] ? 8'h00 : rx_rdata;
                    4'h6: mem_rdata_k = {4'b0000, (k < 6) ? uio_in[3:0] : uio_in[7:4]};
                    4'h7: mem_rdata_k = timer_rdata;
                    4'h9: mem_rdata_k = shared_reg[0];
                    4'hA: mem_rdata_k = shared_reg[1];
                    4'hB: mem_rdata_k = shared_reg[2];
                    4'hC: mem_rdata_k = shared_reg[3];
                    4'hD: mem_rdata_k = crc_result_byte;
                    4'hE: mem_rdata_k = shared_reg[5];
                    default: mem_rdata_k = 8'h00;
                endcase
            end

            wire mem_stall_k =
                (core_mem_re[k] && core_mem_addr[k] == 4'h5 && core_rx_empty[k]) ||
                (core_mem_re[k] && core_mem_addr[k] == 4'h7 && !timer_zero) ||
                (core_mem_re[k] && core_mem_addr[k] == 4'h9 && !shared_valid[0]) ||
                (core_mem_re[k] && core_mem_addr[k] == 4'hA && !shared_valid[1]) ||
                (core_mem_re[k] && core_mem_addr[k] == 4'hB && !shared_valid[2]) ||
                (core_mem_re[k] && core_mem_addr[k] == 4'hC && !shared_valid[3]) ||
                (core_mem_re[k] && core_mem_addr[k] == 4'hD && !shared_valid[4]) ||
                (core_mem_re[k] && core_mem_addr[k] == 4'hE && !shared_valid[5]) ||
                (core_mem_we[k] && core_mem_addr[k] == 4'h4 && tx_full);

            reg tx_overrun_k;
            always @(posedge clk or negedge rst_n_k) begin
                if (!rst_n_k) tx_overrun_k <= 1'b0;
                else if (core_mem_we[k] && core_mem_addr[k] == 4'h4 && tx_full) tx_overrun_k <= 1'b1;
                else if (core_mem_re[k] && core_mem_addr[k] == 4'h8) tx_overrun_k <= 1'b0;
            end
            assign core_tx_overrun_vec[k] = tx_overrun_k;

            cpu_core core (
                .clk(clk), .rst_n(rst_n_k), .run(core_run),
                .shodhana_virama(dbg_halt[k]),
                .pin_state((k < 6) ? uio_in[3:0] : uio_in[7:4]),
                .pin_out(core_pin_out[k]),
                .pin_dir(core_pin_dir[k]),
                .pc(pc_fetch), .inst_ren(inst_ren), .inst_word(inst_word),
                .mem_addr(core_mem_addr[k]), .mem_wdata(core_mem_wdata[k]),
                .mem_we(core_mem_we[k]), .mem_re(core_mem_re[k]),
                .mem_rdata(mem_rdata_k), .mem_stall(mem_stall_k),
                .shared_valid(shared_valid),
                .overrun_flag(tx_overrun_k),
                .shodhana_panjika_sanketa(dbg_reg_addr),
                .shodhana_sanchayaka(core_dbg_acc[k]),
                .shodhana_sahayaka(core_dbg_b[k]),
                .shodhana_dhvaja(core_dbg_flags[k]),
                .shodhana_samanya_panjika(core_dbg_r[k]),
                .pc_ex(core_dbg_pc[k])
            );
        end
    endgenerate

    // ------------------------------------------------------------------------
    // Flat 10x RM_IHPSG13_1P_256x16_c2_bm_bist SRAM Instances (no [] in names)
    // ------------------------------------------------------------------------
    `define INST_SRAM(IDX, INST_NAME) \
        RM_IHPSG13_1P_256x16_c2_bm_bist INST_NAME ( \
            .A_CLK(clk), .A_MEN(sram_men_bus[IDX]), .A_WEN(sram_wr_bus[IDX]), .A_REN(sram_ren_bus[IDX]), \
            .A_ADDR(sram_addr_bus[IDX]), .A_DIN(sram_wdata), .A_DLY(1'b1), .A_DOUT(sram_dout_bus[IDX]), \
            .A_BM(16'hFFFF), .A_BIST_CLK(1'b0), .A_BIST_EN(1'b0), .A_BIST_MEN(1'b0), .A_BIST_WEN(1'b0), \
            .A_BIST_REN(1'b0), .A_BIST_ADDR(8'd0), .A_BIST_DIN(16'd0), .A_BIST_BM(16'd0) \
        );
    `INST_SRAM(0, sram_0)
    `INST_SRAM(1, sram_1)
    `INST_SRAM(2, sram_2)
    `INST_SRAM(3, sram_3)
    `INST_SRAM(4, sram_4)
    `INST_SRAM(5, sram_5)
    `INST_SRAM(6, sram_6)
    `INST_SRAM(7, sram_7)
    `INST_SRAM(8, sram_8)
    `INST_SRAM(9, sram_9)
    `undef INST_SRAM

    // ------------------------------------------------------------------------
    // Two-Wire Debugger (10-Core Readout Mux)
    // ------------------------------------------------------------------------
    wire [3:0] safe_dbg_id = (dbg_core_id <= 4'd9) ? dbg_core_id : 4'd9;

    dvitantri_shodhana dbg_ctrl (
        .clk(clk), .rst_n(rst_n_paridhi),
        .shodhana_ghatika(dbg_sclk),
        .shodhana_nivesha(dbg_din),
        .shodhana_nirgama(dbg_dout),
        .virama_sanketa(dbg_halt),
        .sansadhaka_kramanka(dbg_core_id),
        .panjika_sanketa(dbg_reg_addr),
        .sanchayaka_datta(core_dbg_acc[safe_dbg_id]),
        .sahayaka_datta(core_dbg_b[safe_dbg_id]),
        .dhvaja_datta(core_dbg_flags[safe_dbg_id]),
        .ganaka_sanketa_0(core_dbg_pc[safe_dbg_id]),
        .samanya_panjika(core_dbg_r[safe_dbg_id]),
        .pin_disha_datta({4'b0000, core_pin_dir[safe_dbg_id]}),
        .pin_nirgama_datta({4'b0000, core_pin_out[safe_dbg_id]})
    );

    // ------------------------------------------------------------------------
    // Bidirectional GPIO Bus (Cores 0-5 -> uio[3:0], Cores 6-9 -> uio[7:4])
    // ------------------------------------------------------------------------
    reg [7:0] uio_oe_comb;
    reg [7:0] uio_out_comb;
    integer p_idx;
    always @(*) begin
        uio_oe_comb  = 8'h00;
        uio_out_comb = 8'h00;
        for (p_idx = 0; p_idx < 6; p_idx = p_idx + 1) begin
            uio_oe_comb[3:0]  = uio_oe_comb[3:0]  | core_pin_dir[p_idx];
            uio_out_comb[3:0] = uio_out_comb[3:0] | (core_pin_dir[p_idx] & core_pin_out[p_idx]);
        end
        for (p_idx = 6; p_idx < NUM_CORES; p_idx = p_idx + 1) begin
            uio_oe_comb[7:4]  = uio_oe_comb[7:4]  | core_pin_dir[p_idx];
            uio_out_comb[7:4] = uio_out_comb[7:4] | (core_pin_dir[p_idx] & core_pin_out[p_idx]);
        end
    end
    assign uio_oe  = uio_oe_comb;
    assign uio_out = uio_out_comb;

    // Global Host Interrupt
    wire sarva_dhvaja_sanketa =
        (|core_tx_overrun_vec) | (|(~core_rx_empty)) | (|(~core_tx_empty));

    assign uo_out[1]   = sarva_dhvaja_sanketa;
    assign uo_out[6:2] = 5'b00000;

endmodule
