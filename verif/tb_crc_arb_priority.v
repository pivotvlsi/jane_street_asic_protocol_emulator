`timescale 1ns/1ps

module tb_crc_arb_priority;
    reg  [7:0] ui_in  = 8'h01;
    wire [7:0] uo_out;
    reg  [7:0] uio_in = 8'h00;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;
    reg        ena   = 1'b1;
    reg        clk   = 1'b0;
    reg        rst_n = 1'b0;

    always #10 clk = ~clk;

    tt_um_protocol_emulator dut (
        .ui_in(ui_in), .uo_out(uo_out),
        .uio_in(uio_in), .uio_out(uio_out), .uio_oe(uio_oe),
        .ena(ena), .clk(clk), .rst_n(rst_n)
    );

    integer k;
    reg [9:0] mask;

    initial begin
        rst_n = 1'b0;
        #40;
        rst_n = 1'b1;
        #20;

        force dut.core_mem_wdata[0] = 8'hA0; force dut.core_mem_wdata[1] = 8'hA1;
        force dut.core_mem_wdata[2] = 8'hA2; force dut.core_mem_wdata[3] = 8'hA3;
        force dut.core_mem_wdata[4] = 8'hA4; force dut.core_mem_wdata[5] = 8'hA5;
        force dut.core_mem_wdata[6] = 8'hA6; force dut.core_mem_wdata[7] = 8'hA7;
        force dut.core_mem_wdata[8] = 8'hA8; force dut.core_mem_wdata[9] = 8'hA9;

        // Test simultaneous CRC_DATA (0xD) writes: progressively drop highest core from 9 down to 0
        force dut.core_mem_addr[0] = 4'hD; force dut.core_mem_addr[1] = 4'hD;
        force dut.core_mem_addr[2] = 4'hD; force dut.core_mem_addr[3] = 4'hD;
        force dut.core_mem_addr[4] = 4'hD; force dut.core_mem_addr[5] = 4'hD;
        force dut.core_mem_addr[6] = 4'hD; force dut.core_mem_addr[7] = 4'hD;
        force dut.core_mem_addr[8] = 4'hD; force dut.core_mem_addr[9] = 4'hD;

        for (k = 9; k >= 0; k = k - 1) begin
            mask = (10'd1 << (k + 1)) - 10'd1; // cores 0..k active simultaneously
            force dut.core_mem_we = mask;
            #10;
            if (!dut.crc_feed_we || dut.crc_feed_data !== (8'hA0 + k[7:0])) begin
                $display("FAIL CRC_DATA: mask=%b got we=%b data=0x%02h expected 0x%02h (Core %0d)",
                         mask, dut.crc_feed_we, dut.crc_feed_data, (8'hA0 + k[7:0]), k);
                $finish(1);
            end
        end

        // Test simultaneous CRC_CTRL (0xE) writes: progressively drop highest core from 9 down to 0
        force dut.core_mem_addr[0] = 4'hE; force dut.core_mem_addr[1] = 4'hE;
        force dut.core_mem_addr[2] = 4'hE; force dut.core_mem_addr[3] = 4'hE;
        force dut.core_mem_addr[4] = 4'hE; force dut.core_mem_addr[5] = 4'hE;
        force dut.core_mem_addr[6] = 4'hE; force dut.core_mem_addr[7] = 4'hE;
        force dut.core_mem_addr[8] = 4'hE; force dut.core_mem_addr[9] = 4'hE;

        for (k = 9; k >= 0; k = k - 1) begin
            mask = (10'd1 << (k + 1)) - 10'd1; // cores 0..k active simultaneously
            force dut.core_mem_we = mask;
            #10;
            if (!dut.crc_ctrl_we || dut.crc_ctrl_data !== (8'hA0 + k[7:0])) begin
                $display("FAIL CRC_CTRL: mask=%b got we=%b data=0x%02h expected 0x%02h (Core %0d)",
                         mask, dut.crc_ctrl_we, dut.crc_ctrl_data, (8'hA0 + k[7:0]), k);
                $finish(1);
            end
        end

        $display("PASS: 10-core simultaneous CRC_DATA & CRC_CTRL arbitration priority (Core 9 > ... > Core 0) verified.");
        $finish(0);
    end
endmodule
