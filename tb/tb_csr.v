// ============================================================================
// File: tb/tb_csr.v
// Description: Unit Testbench for Zicsr & M-mode Trap Controller (csr.v)
// ============================================================================

`timescale 1ns / 1ps
`include "rv32i_defs.vh"

module tb_csr;
    reg         clk, rst_n, csr_en, ecall, ebreak, mret, inst_retire, rs1_is_zero;
    reg  [11:0] csr_addr;
    reg  [1:0]  funct3_lo;
    reg  [31:0] pc, csr_wdata;
    wire [31:0] csr_rdata, mtvec, mepc;
    integer errors;

    csr dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .csr_addr    (csr_addr),
        .funct3_lo   (funct3_lo),
        .csr_en      (csr_en),
        .ecall       (ecall),
        .ebreak      (ebreak),
        .mret        (mret),
        .inst_retire (inst_retire),
        .pc          (pc),
        .csr_wdata   (csr_wdata),
        .rs1_is_zero (rs1_is_zero),
        .csr_rdata   (csr_rdata),
        .mtvec       (mtvec),
        .mepc        (mepc)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        errors = 0;
        rst_n = 0; csr_en = 0; ecall = 0; ebreak = 0; mret = 0;
        inst_retire = 0; rs1_is_zero = 0; csr_addr = 0; funct3_lo = 0; pc = 0; csr_wdata = 0;
        repeat (2) @(posedge clk);
        rst_n = 1;

        // 1. CSRRW mscratch = 0xA5A5_0001
        @(negedge clk);
        csr_en = 1; csr_addr = `CSR_MSCRATCH; funct3_lo = 2'b01; csr_wdata = 32'hA5A5_0001;
        @(posedge clk);

        // 2. CSRRS set bits 0x0000_00F0
        @(negedge clk);
        csr_en = 1; csr_addr = `CSR_MSCRATCH; funct3_lo = 2'b10; csr_wdata = 32'h0000_00F0;
        @(posedge clk);

        // 3. Verify mscratch = 0xA5A5_00F1
        @(negedge clk);
        csr_en = 0; csr_addr = `CSR_MSCRATCH;
        #1;
        if (csr_rdata !== 32'hA5A5_00F1) begin
            $display("[FAIL] mscratch=0x%08x, exp 0xA5A500F1", csr_rdata);
            errors = errors + 1;
        end

        // 4. Write mtvec = 0x0000_0100 & trigger ECALL at PC=0x0000_0024
        @(negedge clk);
        csr_en = 1; csr_addr = `CSR_MTVEC; funct3_lo = 2'b01; csr_wdata = 32'h0000_0100;
        @(posedge clk);

        @(negedge clk);
        csr_en = 0; ecall = 1; pc = 32'h0000_0024;
        @(posedge clk);

        @(negedge clk);
        ecall = 0; csr_addr = `CSR_MCAUSE;
        #1;
        if (mepc !== 32'h0000_0024 || csr_rdata !== `CAUSE_ECALL_M || mtvec !== 32'h0000_0100) begin
            $display("[FAIL] ECALL state: mepc=0x%08x mcause=%0d mtvec=0x%08x", mepc, csr_rdata, mtvec);
            errors = errors + 1;
        end

        if (errors == 0) $display("tb_csr: ALL CHECKS PASSED!");
        else             $display("tb_csr: FAILED (%0d errors)", errors);
        $finish;
    end
endmodule
