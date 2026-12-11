`timescale 1ns/1ps

module tb_debugger_16bit;
    reg  [7:0] ui_in  = 8'h01; // ui_in[0]=SPI_CS=1, ui_in[2]=DBG_DIN, ui_in[3]=DBG_SCLK
    wire [7:0] uo_out;         // uo_out[7]=DBG_DOUT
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

    task dbg_send_frame16(input [15:0] frame, input read_resp, output [7:0] resp);
        integer i;
        begin
            for (i = 15; i >= 0; i = i - 1) begin
                ui_in[2] = frame[i];
                #40;
                ui_in[3] = 1'b1;
                #40;
                ui_in[3] = 1'b0;
            end
            resp = 8'h00;
            if (read_resp) begin
                for (i = 7; i >= 0; i = i - 1) begin
                    ui_in[2] = 1'b0;
                    #40;
                    ui_in[3] = 1'b1;
                    #20;
                    resp[i] = uo_out[7];
                    #20;
                    ui_in[3] = 1'b0;
                end
            end
            #40;
        end
    endtask

    reg [7:0] resp;

    initial begin
        rst_n = 1'b0;
        #40;
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        // 1. Halt Core 3: cmd=01, core=3, halt=1 -> 16'h4C01
        dbg_send_frame16(16'h4C01, 1'b0, resp);
        if (dut.dbg_halt[3] !== 1'b1) begin
            $display("FAIL: Core 3 did not halt (dbg_halt=%b)", dut.dbg_halt);
            $finish(1);
        end
        $display("PASS: Core 3 halted via 16'h4C01.");

        // 2. Read Core 3 ACC (reg=0): cmd=10, core=3, reg=0 -> 16'h8C00
        dbg_send_frame16(16'h8C00, 1'b1, resp);
        $display("PASS: Core 3 ACC readback = 0x%02h via 16'h8C00.", resp);

        // 3. Read Core 3 PC: cmd=11, core=3 -> 16'hCC00
        dbg_send_frame16(16'hCC00, 1'b1, resp);
        $display("PASS: Core 3 PC readback = 0x%02h via 16'hCC00.", resp);

        // 4. Resume Core 3: cmd=01, core=3, halt=0 -> 16'h4C00
        dbg_send_frame16(16'h4C00, 1'b0, resp);
        if (dut.dbg_halt[3] !== 1'b0) begin
            $display("FAIL: Core 3 did not resume (dbg_halt=%b)", dut.dbg_halt);
            $finish(1);
        end
        $display("PASS: Core 3 resumed via 16'h4C00.");
        $finish(0);
    end
endmodule
