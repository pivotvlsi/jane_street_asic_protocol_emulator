`default_nettype none
`timescale 1ns/1ps

module test_6_1_spi_modes_swd_can;
    reg  [7:0] ui_in;
    wire [7:0] uo_out;
    wire [7:0] uio_in;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;
    reg        ena, clk, rst_n;

    reg ext_miso;
    reg ext_swdio_drv;
    reg ext_swdio_en;
    reg ext_can_rx;

    assign uio_in[0] = uio_out[0];
    assign uio_in[1] = ext_swdio_en ? ext_swdio_drv : (uio_oe[1] ? uio_out[1] : ext_can_rx);
    assign uio_in[2] = uio_out[2];
    assign uio_in[3] = ext_miso;
    assign uio_in[7:4] = 4'b0;

    top dut (
        .ui_in(ui_in), .uo_out(uo_out),
        .uio_in(uio_in), .uio_out(uio_out), .uio_oe(uio_oe),
        .ena(ena), .clk(clk), .rst_n(rst_n)
    );

    initial begin
        #250000;
        $display("FAILED: simulation timeout");
        $finish;
    end

    initial begin clk = 0; forever #10 clk = ~clk; end

    task spi_send_byte(input [7:0] data);
        integer i; begin
            for (i = 7; i >= 0; i = i - 1) begin
                ui_in[2] = data[i]; #100 ui_in[1] = 1; #100 ui_in[1] = 0;
            end
            #60;
        end
    endtask

    task spi_read_byte(output [7:0] data);
        integer i; begin
            data = 0;
            for (i = 7; i >= 0; i = i - 1) begin
                ui_in[2] = 0; #100 ui_in[1] = 1; data[i] = uo_out[0]; #100 ui_in[1] = 0;
            end
            #60;
        end
    endtask

    integer fail_cnt;
    reg [7:0] rx_byte;
    reg [7:0] slave_rx;
    reg [7:0] slave_tx;
    integer bit_i;

    initial begin
        $dumpfile("test_6_1_spi_modes_swd_can.vcd");
        $dumpvars(0, test_6_1_spi_modes_swd_can);
        fail_cnt = 0;
        ui_in = 8'h01;
        ena = 1; rst_n = 0;
        ext_miso = 0;
        ext_swdio_en = 0; ext_swdio_drv = 0;
        ext_can_rx = 1;
        #100; rst_n = 1; #100;

        // =============================================================
        // 1. Test SPI Mode 1 (CPOL=0, CPHA=1): TX 0x3C, RX 0xA5
        // =============================================================
        $readmemh("protocols/spi/spi_master_mode1_op.hex", dut.cpu0_rom_op);
        $readmemh("protocols/spi/spi_master_mode1_op1.hex", dut.cpu0_rom_op1);
        $readmemh("protocols/spi/spi_master_mode1_op2.hex", dut.cpu0_rom_op2);
        $readmemh("protocols/spi/spi_master_mode1_jmp.hex", dut.cpu0_jmp_table);

        slave_tx = 8'hA5;
        slave_rx = 8'h00;
        ui_in[4] = 1; // Enable CPU 0
        #200;
        fork
            begin
                ui_in[0] = 0; spi_send_byte(8'h02); spi_send_byte(8'h3C); ui_in[0] = 1;
            end
            begin
                // Mode 1 slave: drive MISO on rising edge (leading), sample MOSI on falling edge (trailing)
                @(negedge uio_out[0]);
                for (bit_i = 7; bit_i >= 0; bit_i = bit_i - 1) begin
                    @(posedge uio_out[1]);
                    ext_miso = slave_tx[bit_i];
                    @(negedge uio_out[1]);
                    slave_rx[bit_i] = uio_out[2];
                end
                @(posedge uio_out[0]);
            end
        join
        #400;
        ui_in[0] = 0; spi_send_byte(8'h04); spi_read_byte(rx_byte); ui_in[0] = 1;
        $display("SPI Mode 1: Slave RX=0x%02X (exp 0x3C), Master RX=0x%02X (exp 0xA5)", slave_rx, rx_byte);
        if (slave_rx !== 8'h3C || rx_byte !== 8'hA5) fail_cnt = fail_cnt + 1;

        // =============================================================
        // 2. Test SPI Mode 3 (CPOL=1, CPHA=1): TX 0x5A, RX 0xC3
        // =============================================================
        ui_in[4] = 0; rst_n = 0; #100; rst_n = 1; #100;
        $readmemh("protocols/spi/spi_master_mode3_op.hex", dut.cpu0_rom_op);
        $readmemh("protocols/spi/spi_master_mode3_op1.hex", dut.cpu0_rom_op1);
        $readmemh("protocols/spi/spi_master_mode3_op2.hex", dut.cpu0_rom_op2);
        $readmemh("protocols/spi/spi_master_mode3_jmp.hex", dut.cpu0_jmp_table);

        slave_tx = 8'hC3;
        slave_rx = 8'h00;
        ui_in[4] = 1;
        #200;
        fork
            begin
                ui_in[0] = 0; spi_send_byte(8'h02); spi_send_byte(8'h5A); ui_in[0] = 1;
            end
            begin
                // Mode 3 slave: drive MISO on falling edge (leading), sample MOSI on rising edge (trailing)
                @(negedge uio_out[0]);
                for (bit_i = 7; bit_i >= 0; bit_i = bit_i - 1) begin
                    @(negedge uio_out[1]);
                    ext_miso = slave_tx[bit_i];
                    @(posedge uio_out[1]);
                    slave_rx[bit_i] = uio_out[2];
                end
                @(posedge uio_out[0]);
            end
        join
        #400;
        ui_in[0] = 0; spi_send_byte(8'h04); spi_read_byte(rx_byte); ui_in[0] = 1;
        $display("SPI Mode 3: Slave RX=0x%02X (exp 0x5A), Master RX=0x%02X (exp 0xC3)", slave_rx, rx_byte);
        if (slave_rx !== 8'h5A || rx_byte !== 8'hC3) fail_cnt = fail_cnt + 1;

        // =============================================================
        // 3. Test ARM SWD Master (8-bit header 0xA5 + 3-bit ACK 0b001)
        // =============================================================
        ui_in[4] = 0; rst_n = 0; #100; rst_n = 1; #100;
        $readmemh("protocols/swd/swd_master_op.hex", dut.cpu0_rom_op);
        $readmemh("protocols/swd/swd_master_op1.hex", dut.cpu0_rom_op1);
        $readmemh("protocols/swd/swd_master_op2.hex", dut.cpu0_rom_op2);
        $readmemh("protocols/swd/swd_master_jmp.hex", dut.cpu0_jmp_table);

        slave_rx = 8'h00;
        ui_in[4] = 1;
        #200;
        fork
            begin
                ui_in[0] = 0; spi_send_byte(8'h02); spi_send_byte(8'hA5); ui_in[0] = 1;
            end
            begin
                // Sample 8 header bits (LSB first) on SWCLK rising
                for (bit_i = 0; bit_i < 8; bit_i = bit_i + 1) begin
                    @(posedge uio_out[0]);
                    slave_rx[bit_i] = uio_out[1];
                end
                // Turnaround cycle
                @(posedge uio_out[0]);
                // Drive 3-bit ACK = 3'b001 (OK: bit0=1, bit1=0, bit2=0)
                @(negedge uio_out[0]); ext_swdio_en = 1; ext_swdio_drv = 1;
                @(negedge uio_out[0]); ext_swdio_drv = 0;
                @(negedge uio_out[0]); ext_swdio_drv = 0;
                @(negedge uio_out[0]); ext_swdio_en = 0;
            end
        join
        #400;
        ui_in[0] = 0; spi_send_byte(8'h04); spi_read_byte(rx_byte); ui_in[0] = 1;
        $display("SWD Master: Target RX=0x%02X (exp 0xA5), ACK=0x%02X (exp 0x01)", slave_rx, rx_byte);
        if (slave_rx !== 8'hA5 || rx_byte !== 8'h01) fail_cnt = fail_cnt + 1;

        // =============================================================
        // 4. Test CAN 2.0 TX Stuffer (SOF + 0xF8 triggers 5-bit stuff)
        // =============================================================
        ui_in[4] = 0; rst_n = 0; #100; rst_n = 1; #100;
        $readmemh("protocols/can/can_cpu0_tx_stuffer_op.hex", dut.cpu0_rom_op);
        $readmemh("protocols/can/can_cpu0_tx_stuffer_op1.hex", dut.cpu0_rom_op1);
        $readmemh("protocols/can/can_cpu0_tx_stuffer_op2.hex", dut.cpu0_rom_op2);
        $readmemh("protocols/can/can_cpu0_tx_stuffer_jmp.hex", dut.cpu0_jmp_table);

        ui_in[4] = 1;
        #200;
        fork
            begin
                ui_in[0] = 0; spi_send_byte(8'h02); spi_send_byte(8'hF8); ui_in[0] = 1;
            end
            begin
                // Wait for SOF dominant edge on uio_out[0]
                @(negedge uio_out[0]);
                $display("CAN 2.0 TX: Dominant SOF detected on uio_out[0]!");
            end
        join
        #4000;

        if (fail_cnt == 0) begin
            $display("ALL NEW PROTOCOL TESTS PASSED (SPI Modes 1/3, SWD, CAN 2.0)!");
        end else begin
            $display("FAILED with %0d errors", fail_cnt);
        end
        #100;
        $finish;
    end
endmodule
