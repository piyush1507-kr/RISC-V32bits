// ============================================================================
// File: tb/tb_alu.v
// Description: Standalone Self-Checking Unit Testbench for RV32I ALU
// ============================================================================

`timescale 1ns / 1ps
`include "rv32i_defs.vh"

module tb_alu;
    reg  [31:0] a, b;
    reg  [3:0]  alu_op;
    wire [31:0] result;
    integer errors;

    alu dut (
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .result (result)
    );

    task check;
        input [31:0] in_a, in_b;
        input [3:0]  op;
        input [31:0] exp;
        input [63:0] name;
        begin
            a = in_a; b = in_b; alu_op = op;
            #1;
            if (result !== exp) begin
                $display("[FAIL] %s: got 0x%08x, exp 0x%08x", name, result, exp);
                errors = errors + 1;
            end else begin
                $display("[PASS] %s = 0x%08x", name, result);
            end
        end
    endtask

    initial begin
        errors = 0;
        check(32'd15,        32'd25,       `ALU_ADD,  32'd40,        "ADD     ");
        check(32'd15,        32'd25,       `ALU_SUB,  32'hFFFFFFF6,  "SUB     ");
        check(32'h0000_0001, 32'd4,        `ALU_SLL,  32'h0000_0010, "SLL     ");
        check(32'hFFFF_FFF0, 32'd10,       `ALU_SLT,  32'd1,         "SLT     ");
        check(32'hFFFF_FFF0, 32'd10,       `ALU_SLTU, 32'd0,         "SLTU    ");
        check(32'h00FF_00FF, 32'h0F0F_0F0F,`ALU_XOR,  32'h0FF0_0FF0, "XOR     ");
        check(32'h8000_0000, 32'd4,        `ALU_SRL,  32'h0800_0000, "SRL     ");
        check(32'h8000_0000, 32'd4,        `ALU_SRA,  32'hF800_0000, "SRA     ");
        check(32'hF0F0_0000, 32'h0000_0F0F,`ALU_OR,   32'hF0F0_0F0F, "OR      ");
        check(32'hF0F0_FFFF, 32'h0F0F_00FF,`ALU_AND,  32'h0000_00FF, "AND     ");

        if (errors == 0) $display("tb_alu: ALL 10 CHECKS PASSED!");
        else             $display("tb_alu: FAILED (%0d errors)", errors);
        $finish;
    end
endmodule
