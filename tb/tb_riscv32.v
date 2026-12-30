// ============================================================================
// File: tb/tb_riscv32.v
// Description: Simple Self-Checking Testbench for the 5-Stage RV32I Processor
// ============================================================================

`timescale 1ns / 1ps

module tb_riscv32;
    reg         clk   = 1'b0;
    reg         rst_n = 1'b0;
    wire [15:0] pc_low_out;
    wire        wb_we_out;
    wire [4:0]  wb_rd_out;
    wire [15:0] wb_data_low_out;

    integer cycles = 0;
    integer errors = 0;

    // 1. Connect the 5-stage RV32I CPU
    riscv32_top #(
        .HEX_FILE ("programs/test_all.hex")
    ) dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .pc_low_out      (pc_low_out),
        .wb_we_out       (wb_we_out),
        .wb_rd_out       (wb_rd_out),
        .wb_data_low_out (wb_data_low_out)
    );

    // 2. Clock generator (10 ns period = 100 MHz)
    always #5 clk = ~clk;

    // 3. Helper task to verify a register value
    task check(input [4:0] r, input [31:0] expected);
        begin
            if (dut.u_regfile.regs[r] !== expected) begin
                $display("FAIL: x%0d = 0x%08h (expected 0x%08h)", r, dut.u_regfile.regs[r], expected);
                errors = errors + 1;
            end
        end
    endtask

    // 4. Reset, run until done (x31 == 0xCAFEBABE), then check results
    initial begin
        $dumpfile("riscv32.vcd");
        $dumpvars(0, tb_riscv32);

        // Hold reset for 2 clock cycles
        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        // Wait for program completion (max 400 cycles)
        while ((dut.u_regfile.regs[31] !== 32'hCAFEBABE) && (cycles < 400)) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        repeat (5) @(posedge clk);

        // Check key registers (ALU, forwarding, load-use stall, LSU, branches, JAL/JALR, Fib)
        check(5'd0,  32'd0);          // x0 hardwired to 0
        check(5'd1,  32'd10);         // ADDI
        check(5'd2,  32'd30);         // EX->EX forwarding
        check(5'd3,  32'd40);         // MEM->EX forwarding
        check(5'd4,  32'd20);         // SUB
        check(5'd11, 32'hFFFFFFFC);   // SRAI (-16 >>> 2 = -4)
        check(5'd12, 32'd1);          // SLT (signed)
        check(5'd13, 32'd0);          // SLTU (unsigned)
        check(5'd15, 32'd55);         // Fibonacci(10)
        check(5'd16, 32'h12345678);   // LW from .data (0x2000)
        check(5'd17, 32'h12345682);   // Load-use stall + ADD
        check(5'd19, 32'hFFFFFF88);   // LB (sign-extended)
        check(5'd20, 32'h00000088);   // LBU (zero-extended)
        check(5'd22, 32'h00000FFE);   // SH + LHU
        check(5'd23, 32'd1);          // Branch flush check
        check(5'd26, 32'd21);         // JAL / JALR subroutine
        check(5'd31, 32'hCAFEBABE);   // Done sentinel

        // Check .text write protection (store to 0x0000 must be blocked)
        if (dut.u_mem.ram[0] === 32'h12345678) begin
            $display("FAIL: .text region was overwritten at 0x0000");
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS: All RV32I tests passed in %0d cycles!", cycles);
        else
            $display("FAIL: %0d error(s) found.", errors);

        $finish;
    end
endmodule
