`default_nettype none

// ============================================================================
// Pipelined 2-Stage (IF -> EX) 8-Bit Accumulator Core for 256x16 SRAM
// Instruction format (16-bit):
//   [15:12] = opcode
//   [11:8]  = op1 (4-bit register / pin index)
//   [7:0]   = imm8 (LOADI/LOADIB) or direct 8-bit jump target (JMP/JMPNZ/JMPC)
// ============================================================================
module cpu_core (
    input  wire        clk,
    input  wire        rst_n,

    // CPU Control
    input  wire        run,
    input  wire        shodhana_virama,

    // Physical Pin Interface (4-bit per core)
    input  wire [3:0]  pin_state,
    output reg  [3:0]  pin_out,
    output reg  [3:0]  pin_dir,

    // Synchronous 256x16 SRAM Fetch Interface
    output wire [7:0]  pc,
    output wire        inst_ren,
    input  wire [15:0] inst_word,

    // Memory-Mapped IO Interface
    output wire [3:0]  mem_addr,
    output wire [7:0]  mem_wdata,
    output wire        mem_we,
    output wire        mem_re,
    input  wire [7:0]  mem_rdata,
    input  wire        mem_stall,

    // Status inputs
    input  wire [5:0]  shared_valid,
    input  wire        overrun_flag,

    // Two-Wire Debug Readout Direct Taps
    input  wire [3:0]  shodhana_panjika_sanketa,
    output wire [7:0]  shodhana_sanchayaka,
    output wire [7:0]  shodhana_sahayaka,
    output wire [7:0]  shodhana_dhvaja,
    output wire [7:0]  shodhana_samanya_panjika,
    output reg  [7:0]  pc_ex
);

    reg [7:0] acc;
    reg [7:0] b_reg;
    reg       flag_zero;
    reg       flag_carry;
    reg [7:0] r2;
    reg [7:0] r3;

    // Pipeline State (IF -> EX)
    reg [7:0]  pc_if;
    reg        flush_ex;        // 1 = EX holds a bubble (reset / taken branch)
    reg        skid_valid;
    reg [15:0] skid_inst;

    wire [15:0] active_inst = flush_ex ? 16'h6000 : (skid_valid ? skid_inst : inst_word); // 0x6 = NOP
    wire [3:0]  opcode      = active_inst[15:12];
    wire [3:0]  op1         = active_inst[11:8];
    wire [7:0]  imm8        = active_inst[7:0];

    wire [7:0] dhvaja_panjika = {1'b0, overrun_flag, 4'b0000, flag_carry, flag_zero};

    assign shodhana_sanchayaka      = acc;
    assign shodhana_sahayaka        = b_reg;
    assign shodhana_dhvaja          = dhvaja_panjika;
    assign shodhana_samanya_panjika = (shodhana_panjika_sanketa == 4'h2) ? r2 :
                                      (shodhana_panjika_sanketa == 4'h3) ? r3 : 8'd0;

    wire is_jump;
    decoder dec (
        .opcode(opcode),
        .is_jump(is_jump)
    );

    wire [8:0] add_res = acc + b_reg;
    wire [8:0] sub_res = acc - b_reg;

    function is_internal_reg(input [3:0] addr);
        begin
            is_internal_reg = (addr <= 4'h3) || (addr == 4'h8) || (addr == 4'hF);
        end
    endfunction

    wire active_exec = run && !shodhana_virama && !flush_ex;
    assign mem_addr  = op1;
    assign mem_wdata = acc;
    assign mem_we    = (opcode == 4'hC && (!is_internal_reg(op1) || op1 == 4'h8) && active_exec);
    assign mem_re    = (opcode == 4'hB && (!is_internal_reg(op1) || op1 == 4'h8) && active_exec);

    wire take_branch = active_exec && (
        (opcode == 4'hD) ||
        (opcode == 4'hE && !flag_zero) ||
        (opcode == 4'hF && flag_carry)
    );

    // Registered fetch address & SRAM read enable (zero combinational loop to SRAM A_ADDR)
    assign pc       = pc_if;
    assign inst_ren = run && !shodhana_virama && !mem_stall;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc_if      <= 8'd0;
            pc_ex      <= 8'd0;
            flush_ex   <= 1'b1;
            skid_valid <= 1'b0;
            skid_inst  <= 16'h6000;
            acc        <= 8'd0;
            b_reg      <= 8'd0;
            r2         <= 8'd0;
            r3         <= 8'd0;
            flag_zero  <= 1'b0;
            flag_carry <= 1'b0;
            pin_out    <= 4'd0;
            pin_dir    <= 4'd0;
        end else if (!run) begin
            pc_if      <= 8'd0;
            pc_ex      <= 8'd0;
            flush_ex   <= 1'b1;
            skid_valid <= 1'b0;
        end else if (!shodhana_virama) begin
            if (mem_stall) begin
                // Capture SRAM output once on stall entry so it is not lost
                if (!skid_valid && !flush_ex) begin
                    skid_inst  <= inst_word;
                    skid_valid <= 1'b1;
                end
            end else begin
                skid_valid <= 1'b0;

                // Execute Stage (if not bubble)
                if (!flush_ex) begin
                    case (opcode)
                        4'h0: begin acc <= add_res[7:0]; flag_carry <= add_res[8]; flag_zero <= (add_res[7:0] == 0); end
                        4'h1: begin acc <= sub_res[7:0]; flag_carry <= sub_res[8]; flag_zero <= (sub_res[7:0] == 0); end
                        4'h2: begin acc <= acc & b_reg; flag_zero <= ((acc & b_reg) == 0); end
                        4'h3: begin acc <= acc ^ b_reg; flag_zero <= ((acc ^ b_reg) == 0); end
                        4'h4: begin flag_carry <= acc[0]; acc <= {1'b0, acc[7:1]}; flag_zero <= ({1'b0, acc[7:1]} == 0); end
                        4'h5: begin flag_carry <= acc[7]; acc <= {acc[6:0], 1'b0}; flag_zero <= ({acc[6:0], 1'b0} == 0); end
                        4'h6: begin /* NOP */ end
                        4'h7: begin b_reg <= imm8; end
                        4'h8: begin pin_out[op1[1:0]] <= 1'b0; end
                        4'h9: begin pin_out[op1[1:0]] <= 1'b1; end
                        4'hA: begin acc <= imm8; flag_zero <= (imm8 == 0); end
                        4'hB: begin // LOAD
                            if (is_internal_reg(op1)) begin
                                if (op1 == 4'h0) begin acc <= acc; flag_zero <= (acc == 0); end
                                else if (op1 == 4'h1) begin acc <= b_reg; flag_zero <= (b_reg == 0); end
                                else if (op1 == 4'h2) begin acc <= r2; flag_zero <= (r2 == 0); end
                                else if (op1 == 4'h3) begin acc <= r3; flag_zero <= (r3 == 0); end
                                else if (op1 == 4'h8) begin acc <= dhvaja_panjika; flag_zero <= (dhvaja_panjika == 0); end
                                else begin acc <= {pin_state, pin_dir}; flag_zero <= ({pin_state, pin_dir} == 0); end
                            end else begin
                                acc <= mem_rdata;
                                flag_zero <= (mem_rdata == 0);
                            end
                        end
                        4'hC: begin // STORE
                            if (is_internal_reg(op1)) begin
                                if (op1 == 4'h1) b_reg <= acc;
                                else if (op1 == 4'h2) r2 <= acc;
                                else if (op1 == 4'h3) r3 <= acc;
                                else if (op1 == 4'hF) pin_dir <= acc[3:0];
                            end
                        end
                        default: begin /* Jumps handled below */ end
                    endcase
                end

                // Fetch / Branch PC update
                if (take_branch) begin
                    pc_ex    <= pc_if;
                    pc_if    <= imm8;
                    flush_ex <= 1'b1; // 1-cycle bubble while target inst fetches from SRAM
                end else begin
                    pc_ex    <= pc_if;
                    pc_if    <= pc_if + 8'd1;
                    flush_ex <= 1'b0;
                end
            end
        end
    end

endmodule
