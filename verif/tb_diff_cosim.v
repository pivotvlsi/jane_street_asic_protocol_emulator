`default_nettype none
`timescale 1ns/1ps

// ============================================================================
// Differential Co-Simulation Harness for 2-Stage Pipelined cpu_core + SRAM
// ============================================================================
module tb_diff_cosim;
    reg clk = 0;
    always #10 clk = ~clk;

    reg rst_n;
    reg run;
    reg shodhana_virama;
    reg [3:0] pin_state;
    wire [3:0] pin_out, pin_dir;

    wire [7:0]  pc;
    wire        inst_ren;
    wire [15:0] inst_word;

    RM_IHPSG13_1P_256x16_c2_bm_bist sram (
        .A_CLK(clk), .A_MEN(inst_ren), .A_WEN(1'b0), .A_REN(inst_ren),
        .A_ADDR(pc), .A_DIN(16'd0), .A_DLY(1'b1), .A_DOUT(inst_word), .A_BM(16'hFFFF),
        .A_BIST_CLK(1'b0), .A_BIST_EN(1'b0), .A_BIST_MEN(1'b0), .A_BIST_WEN(1'b0),
        .A_BIST_REN(1'b0), .A_BIST_ADDR(8'd0), .A_BIST_DIN(16'd0), .A_BIST_BM(16'd0)
    );

    wire [3:0] mem_addr;
    wire [7:0] mem_wdata;
    wire mem_we, mem_re;
    reg [7:0] mem_rdata;
    wire mem_stall;

    reg [7:0] rx_wdata;
    reg rx_we;
    wire [7:0] rx_rdata;
    wire rx_empty, rx_full;
    wire rx_re = (mem_addr == 4'h5) && mem_re && !rx_empty;
    fifo rx_fifo (.clk(clk), .rst_n(rst_n), .wdata(rx_wdata), .we(rx_we), .rdata(rx_rdata), .re(rx_re), .empty(rx_empty), .full(rx_full));

    wire [7:0] tx_rdata;
    wire tx_empty, tx_full;
    wire tx_we = (mem_addr == 4'h4) && mem_we && !tx_full;
    reg tx_re;
    fifo tx_fifo (.clk(clk), .rst_n(rst_n), .wdata(mem_wdata), .we(tx_we), .rdata(tx_rdata), .re(tx_re), .empty(tx_empty), .full(tx_full));

    wire [7:0] timer_rdata;
    wire timer_zero;
    timer tmr (.clk(clk), .rst_n(rst_n), .wdata(mem_wdata), .we_l(mem_addr == 4'h7 && mem_we), .we_h(mem_addr == 4'h8 && mem_we), .rdata_l(timer_rdata), .is_zero(timer_zero));

    always @(*) begin
        mem_rdata = 8'h00;
        if (mem_addr == 4'h5) mem_rdata = rx_empty ? 8'h00 : rx_rdata;
        else if (mem_addr == 4'h6) mem_rdata = pin_state;
        else if (mem_addr == 4'h7) mem_rdata = timer_rdata;
    end

    assign mem_stall = (mem_re && mem_addr == 4'h5 && rx_empty) ||
                       (mem_re && mem_addr == 4'h7 && !timer_zero) ||
                       (mem_we && mem_addr == 4'h4 && tx_full);

    reg overrun_flag;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) overrun_flag <= 1'b0;
        else if (mem_we && mem_addr == 4'h4 && tx_full) overrun_flag <= 1'b1;
        else if (mem_re && mem_addr == 4'h8) overrun_flag <= 1'b0;
    end

    wire [7:0] dbg_acc, dbg_b, dbg_flags, dbg_r, dbg_pc;

    cpu_core dut (
        .clk(clk), .rst_n(rst_n), .run(run), .shodhana_virama(shodhana_virama),
        .pin_state(pin_state), .pin_out(pin_out), .pin_dir(pin_dir),
        .pc(pc), .inst_ren(inst_ren), .inst_word(inst_word),
        .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_we(mem_we), .mem_re(mem_re),
        .mem_rdata(mem_rdata), .mem_stall(mem_stall),
        .shared_valid(6'b0), .overrun_flag(overrun_flag),
        .shodhana_panjika_sanketa(4'h2),
        .shodhana_sanchayaka(dbg_acc), .shodhana_sahayaka(dbg_b),
        .shodhana_dhvaja(dbg_flags), .shodhana_samanya_panjika(dbg_r),
        .pc_ex(dbg_pc)
    );

    integer cyc, fd;
    reg [7:0] stim_pin [0:1023];
    reg [7:0] stim_rx  [0:1023];
    reg prev_tx_we;
    reg [7:0] prev_tx_wdata;

    initial begin
        $readmemh("verif/tmp_inst.hex", sram.mem);
        $readmemh("verif/tmp_pin.hex", stim_pin);
        $readmemh("verif/tmp_rx.hex", stim_rx);

        fd = $fopen("verif/rtl_trace.txt", "w");
        rst_n = 0; run = 1; shodhana_virama = 0;
        pin_state = 8'h00; rx_wdata = 0; rx_we = 0; tx_re = 0;
        @(negedge clk);
        @(negedge clk);
        rst_n = 1;

        for (cyc = 0; cyc < 500; cyc = cyc + 1) begin
            pin_state = stim_pin[cyc];
            rx_we = (cyc >= 20 && cyc < 84) ? 1'b1 : 1'b0;
            rx_wdata = stim_rx[cyc];
            tx_re = (!tx_empty && (cyc % 3 == 0));
            #1;
            prev_tx_we = tx_we;
            prev_tx_wdata = tx_we ? mem_wdata : 8'h00;
            @(posedge clk);
            #1;
            $fwrite(fd, "%0d %02x %02x %02x %02x %02x %02x %02x %02x\n",
                cyc, pc, dbg_acc, dbg_b, dbg_flags[1:0], pin_out, pin_dir,
                prev_tx_wdata, prev_tx_we);
            @(negedge clk);
        end
        $fclose(fd);
        $finish;
    end
endmodule
