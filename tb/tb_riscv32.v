// ============================================================================
// File: tb/tb_riscv32.v
// Description: Self-Checking SoC Testbench for 32-bit Pipelined RV32I+Zicsr CPU
//              Runs programs/test_all.hex by default (or +HEX=<file>)
// ============================================================================

`timescale 1ns / 1ps

module tb_riscv32;
    reg         clk;
    reg         rst_n;
    wire        uart_tx_valid;
    wire [7:0]  uart_tx_byte;
    wire [15:0] pc_low_out;
    wire        wb_we_out;
    wire [4:0]  wb_rd_out;
    wire [15:0] wb_data_low_out;

    integer errors;
    integer cycles;

    riscv32_top #(
        .HEX_FILE ("programs/test_all.hex")
    ) dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .uart_tx_valid   (uart_tx_valid),
        .uart_tx_byte    (uart_tx_byte),
        .pc_low_out      (pc_low_out),
        .wb_we_out       (wb_we_out),
        .wb_rd_out       (wb_rd_out),
        .wb_data_low_out (wb_data_low_out)
    );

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
        repeat (3) @(posedge clk);
        rst_n  = 1'b1;

        while ((dut.u_regfile.regs[31] !== 32'hCAFEBABE) && (cycles < 400)) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        repeat (5) @(posedge clk);

        $display("============================================================");
        $display("  RISC-V32bits (RV32I + Zicsr SoC) End-to-End Verification");
        $display("  Completed in %0d cycles", cycles);
        $display("============================================================");

        check_reg(5'd0,  32'h00000000); // x0 hardwired 0
        check_reg(5'd1,  32'd10);
        check_reg(5'd2,  32'd30);       // EX->EX forward
        check_reg(5'd3,  32'd40);       // MEM->EX + EX->EX forward
        check_reg(5'd4,  32'd20);
        check_reg(5'd5,  32'd10);
        check_reg(5'd6,  32'd30);
        check_reg(5'd7,  32'd20);
        check_reg(5'd8,  32'd40);
        check_reg(5'd9,  32'd20);
        check_reg(5'd10, 32'hFFFFFFF0);
        check_reg(5'd11, 32'hFFFFFFFC);
        check_reg(5'd12, 32'd1);
        check_reg(5'd13, 32'd0);
        check_reg(5'd14, 32'h12345678);
        check_reg(5'd15, 32'd55);       // Fibonacci(10)
        check_reg(5'd16, 32'h12345678); // LW from .data (0x2000)
        check_reg(5'd17, 32'h12345682); // Load-use stall + ADD
        check_reg(5'd19, 32'hFFFFFF88); // LB sign-extended
        check_reg(5'd20, 32'h00000088); // LBU zero-extended
        check_reg(5'd22, 32'h00000FFE); // SH + LHU
        check_reg(5'd23, 32'd2);        // Branch flush (1) + ECALL trap handler (+1)
        check_reg(5'd26, 32'd21);       // JAL/JALR triple_fn(7)
        check_reg(5'd29, 32'h12345678); // Zicsr mscratch readback
        check_reg(5'd31, 32'hCAFEBABE); // Sentinel

        // Verify .text[0] was NOT overwritten by illegal SW to 0x0000
        if (dut.u_mem.ram[0] === 32'h12345678) begin
            $display("[FAIL] .text write protection violated at ram[0]!");
            errors = errors + 1;
        end else begin
            $display("[PASS] .text write protection intact (ram[0] = 0x%08x)", dut.u_mem.ram[0]);
        end

        $display("============================================================");
        if (errors == 0) $display("  ALL TESTS PASSED! (0 errors)");
        else             $display("  TESTBENCH FAILED with %0d error(s)!", errors);
        $display("============================================================");
        $finish;
    end
endmodule
