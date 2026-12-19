// ============================================================================
// File: tb/tb_riscv32.v
// Description: Self-Checking Testbench for 32-bit Pipelined RISC-V (RV32I) CPU
// ============================================================================

`timescale 1ns / 1ps

module tb_riscv32;
    reg         clk;
    reg         rst_n;
    wire [31:0] pc_out;
    wire [31:0] inst_out;
    wire [31:0] alu_result_out;
    wire        wb_we_out;
    wire [4:0]  wb_rd_out;
    wire [31:0] wb_data_out;

    integer errors;
    integer cycles;

    riscv32_top #(
        .IMEM_DEPTH    (1024),
        .DMEM_BYTES    (4096),
        .IMEM_HEX_FILE ("programs/program.hex")
    ) dut (
        .clk            (clk),
        .rst_n          (rst_n),
        .pc_out         (pc_out),
        .inst_out       (inst_out),
        .alu_result_out (alu_result_out),
        .wb_we_out      (wb_we_out),
        .wb_rd_out      (wb_rd_out),
        .wb_data_out    (wb_data_out)
    );

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check_reg;
        input [4:0]  idx;
        input [31:0] expected;
        reg   [31:0] actual;
        begin
            actual = dut.u_regfile.regs[idx];
            if (actual !== expected) begin
                $display("[FAIL] x%02d: got 0x%08x, expected 0x%08x", idx, actual, expected);
                errors = errors + 1;
            end else begin
                $display("[PASS] x%02d = 0x%08x", idx, actual);
            end
        end
    endtask

    initial begin
        $dumpfile("riscv32.vcd");
        $dumpvars(0, tb_riscv32);

        errors = 0;
        cycles = 0;
        rst_n  = 1'b0;

        // Hold reset for 3 cycles
        repeat (3) @(posedge clk);
        rst_n = 1'b1;

        // Run until PASS sentinel reaches x31 or timeout
        while ((dut.u_regfile.regs[31] !== 32'hCAFEBABE) && (cycles < 300)) begin
            @(posedge clk);
            cycles = cycles + 1;
        end

        // Allow pipeline to settle in halt loop
        repeat (5) @(posedge clk);

        $display("============================================================");
        $display("  RISC-V RV32I 5-Stage Pipelined Processor Verification");
        $display("  Completed in %0d cycles", cycles);
        $display("============================================================");

        // Verify all architectural expectations
        check_reg(5'd0,  32'h00000000); // x0 hardwired 0
        check_reg(5'd1,  32'd10);       // ADDI
        check_reg(5'd2,  32'd30);       // EX->EX forward
        check_reg(5'd3,  32'd40);       // MEM->EX + EX->EX forward
        check_reg(5'd4,  32'd20);       // SUB
        check_reg(5'd5,  32'd10);       // AND
        check_reg(5'd6,  32'd30);       // OR
        check_reg(5'd7,  32'd20);       // XOR
        check_reg(5'd8,  32'd40);       // SLLI
        check_reg(5'd9,  32'd20);       // SRLI
        check_reg(5'd10, 32'hFFFFFFF0); // -16
        check_reg(5'd11, 32'hFFFFFFFC); // SRAI (-4)
        check_reg(5'd12, 32'd1);        // SLT signed
        check_reg(5'd13, 32'd0);        // SLTU unsigned
        check_reg(5'd14, 32'h12345678); // LUI + ADDI
        check_reg(5'd15, 32'd55);       // Fibonacci(10)
        check_reg(5'd16, 32'h12345678); // LW
        check_reg(5'd17, 32'h12345682); // Load-Use Stall + ADD
        check_reg(5'd19, 32'hFFFFFF88); // LB sign-extended
        check_reg(5'd20, 32'h00000088); // LBU zero-extended
        check_reg(5'd22, 32'h00000FFE); // SH + LHU
        check_reg(5'd23, 32'd1);        // Branch flush verification
        check_reg(5'd26, 32'd21);       // JAL/JALR triple_fn(7)
        check_reg(5'd31, 32'hCAFEBABE); // Sentinel

        $display("============================================================");
        if (errors == 0) begin
            $display("  ALL TESTS PASSED! (0 errors)");
        end else begin
            $display("  TESTBENCH FAILED with %0d error(s)!", errors);
        end
        $display("============================================================");
        $finish;
    end
endmodule
