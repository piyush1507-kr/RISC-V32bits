// ============================================================================
// File: tb/tb_alu.v
// Description: Simple Self-Checking Unit Testbench for 32-bit RV32I ALU
// ============================================================================

`timescale 1ns / 1ps
`include "rv32i_defs.vh"

module tb_alu;
    reg  [31:0] a, b;
    reg  [3:0]  alu_op;
    wire [31:0] result;
    integer     errors = 0;

    // 1. Connect ALU
    alu dut (
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .result (result)
    );

    // 2. Helper task to test one ALU operation
    task test_op(input [31:0] in_a, input [31:0] in_b, input [3:0] op, input [31:0] expected);
        begin
            a = in_a; b = in_b; alu_op = op;
            #1;
            if (result !== expected) begin
                $display("FAIL: op=%0d got 0x%08h (expected 0x%08h)", op, result, expected);
                errors = errors + 1;
            end
        end
    endtask

    // 3. Test all 10 RV32I ALU operations
    initial begin
        test_op(32'd15,        32'd25,        `ALU_ADD,  32'd40);
        test_op(32'd15,        32'd25,        `ALU_SUB,  32'hFFFFFFF6);
        test_op(32'h0000_0001, 32'd4,         `ALU_SLL,  32'h0000_0010);
        test_op(32'hFFFF_FFF0, 32'd10,        `ALU_SLT,  32'd1);
        test_op(32'hFFFF_FFF0, 32'd10,        `ALU_SLTU, 32'd0);
        test_op(32'h00FF_00FF, 32'h0F0F_0F0F, `ALU_XOR,  32'h0FF0_0FF0);
        test_op(32'h8000_0000, 32'd4,         `ALU_SRL,  32'h0800_0000);
        test_op(32'h8000_0000, 32'd4,         `ALU_SRA,  32'hF800_0000);
        test_op(32'hF0F0_0000, 32'h0000_0F0F, `ALU_OR,   32'hF0F0_0F0F);
        test_op(32'hF0F0_FFFF, 32'h0F0F_00FF, `ALU_AND,  32'h0000_00FF);

        if (errors == 0)
            $display("PASS: All 10 ALU operations passed!");
        else
            $display("FAIL: ALU testbench failed with %0d error(s).", errors);

        $finish;
    end
endmodule
