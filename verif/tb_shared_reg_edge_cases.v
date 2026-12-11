`timescale 1ns/1ps

module tb_shared_reg_edge_cases;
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

    initial begin
        rst_n = 1'b0;
        #40;
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        // 1. Two/three cores writing the same shared register simultaneously (Core 8 > Core 1, Core 9 > Core 8 & Core 0)
        force dut.core_mem_we = 10'b01_0000_0010;
        force dut.core_mem_addr[1] = 4'h9; force dut.core_mem_wdata[1] = 8'h11;
        force dut.core_mem_addr[8] = 4'h9; force dut.core_mem_wdata[8] = 8'h88;
        @(posedge clk);
        #1;
        release dut.core_mem_we;
        release dut.core_mem_addr[1]; release dut.core_mem_wdata[1];
        release dut.core_mem_addr[8]; release dut.core_mem_wdata[8];
        if (dut.shared_reg[0] !== 8'h88 || dut.shared_valid[0] !== 1'b1) begin
            $display("FAIL Case 1a: shared_reg[0]=0x%02h valid=%b", dut.shared_reg[0], dut.shared_valid[0]);
            $finish(1);
        end
        force dut.core_mem_we = 10'b11_0000_0001; // Core 9, Core 8, Core 0
        force dut.core_mem_addr[0] = 4'h9; force dut.core_mem_wdata[0] = 8'h00;
        force dut.core_mem_addr[8] = 4'h9; force dut.core_mem_wdata[8] = 8'h88;
        force dut.core_mem_addr[9] = 4'h9; force dut.core_mem_wdata[9] = 8'h99;
        @(posedge clk);
        #1;
        release dut.core_mem_we;
        release dut.core_mem_addr[0]; release dut.core_mem_wdata[0];
        release dut.core_mem_addr[8]; release dut.core_mem_wdata[8];
        release dut.core_mem_addr[9]; release dut.core_mem_wdata[9];
        if (dut.shared_reg[0] !== 8'h99 || dut.shared_valid[0] !== 1'b1) begin
            $display("FAIL Case 1b: Core 9 did not win over Core 8 & 0 (shared_reg[0]=0x%02h)", dut.shared_reg[0]);
            $finish(1);
        end
        $display("PASS Case 1: Simultaneous writes resolved to Core 8 (0x88) and Core 9 > Core 8 & 0 (0x99).");

        // 2. Two cores reading the same valid register simultaneously
        force dut.core_mem_re = 10'b00_0010_0100; // Core 2 and Core 5
        force dut.core_mem_addr[2] = 4'h9;
        force dut.core_mem_addr[5] = 4'h9;
        #1;
        if (dut.core_gen[2].mem_stall_k || dut.core_gen[5].mem_stall_k) begin
            $display("FAIL Case 2: unexpected stall on valid simultaneous read");
            $finish(1);
        end
        @(posedge clk);
        #1;
        release dut.core_mem_re;
        release dut.core_mem_addr[2];
        release dut.core_mem_addr[5];
        if (dut.shared_valid[0] !== 1'b0) begin
            $display("FAIL Case 2: shared_valid[0] did not clear after simultaneous read");
            $finish(1);
        end
        $display("PASS Case 2: Simultaneous read succeeded without stall and cleared valid.");

        // 3. Writer updating a register while another core consumes it
        force dut.core_mem_we = 10'b00_0000_1000; // Core 3 writes 0x22 first
        force dut.core_mem_addr[3] = 4'hA; force dut.core_mem_wdata[3] = 8'h22;
        @(posedge clk);
        #1;
        force dut.core_mem_we = 10'b00_0000_1000; // Core 3 writes 0x33
        force dut.core_mem_addr[3] = 4'hA; force dut.core_mem_wdata[3] = 8'h33;
        force dut.core_mem_re = 10'b00_0001_0000; // Core 4 reads
        force dut.core_mem_addr[4] = 4'hA;
        @(posedge clk);
        #1;
        release dut.core_mem_we; release dut.core_mem_re;
        release dut.core_mem_addr[3]; release dut.core_mem_wdata[3];
        release dut.core_mem_addr[4];
        if (dut.shared_reg[1] !== 8'h33 || dut.shared_valid[1] !== 1'b1) begin
            $display("FAIL Case 3: shared_reg[1]=0x%02h valid=%b", dut.shared_reg[1], dut.shared_valid[1]);
            $finish(1);
        end
        $display("PASS Case 3: Concurrent write+read updated data to 0x33 and kept valid=1.");

        // 4. Consumer stalled while producer is halted
        force dut.dbg_halt = 10'b00_1000_0000; // Halt Core 7
        force dut.core_mem_re = 10'b00_0100_0000; // Core 6 reads SHARED_2 (0xB)
        force dut.core_mem_addr[6] = 4'hB;
        #1;
        if (!dut.core_gen[6].mem_stall_k) begin
            $display("FAIL Case 4: Core 6 did not stall on empty SHARED_2 while producer Core 7 halted");
            $finish(1);
        end
        release dut.dbg_halt;
        release dut.core_mem_re;
        release dut.core_mem_addr[6];
        $display("PASS Case 4: Consumer Core 6 stalled on empty SHARED_2 while producer Core 7 halted.");

        // 5. Reset during a pending shared-register transaction
        force dut.core_mem_we = 10'b10_0000_0000; // Core 9 writes SHARED_3 (0xC)
        force dut.core_mem_addr[9] = 4'hC; force dut.core_mem_wdata[9] = 8'h55;
        @(posedge clk);
        #1;
        release dut.core_mem_we;
        release dut.core_mem_addr[9]; release dut.core_mem_wdata[9];
        rst_n = 1'b0;
        #20;
        if (dut.shared_valid !== 6'b0 || dut.shared_reg[3] !== 8'h00) begin
            $display("FAIL Case 5: reset did not clear shared_valid=%b shared_reg[3]=0x%02h", dut.shared_valid, dut.shared_reg[3]);
            $finish(1);
        end
        $display("PASS Case 5: Reset cleared pending shared-register state.");
        $finish(0);
    end
endmodule
