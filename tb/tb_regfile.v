// ============================================================================
// File: tb/tb_regfile.v
// Description: Unit Testbench for Register File (x0 hardwired 0 + WB->ID bypass)
// ============================================================================

`timescale 1ns / 1ps

module tb_regfile;
    reg         clk, rst_n, we;
    reg  [4:0]  rs1_addr, rs2_addr, rd_addr;
    reg  [31:0] rd_data;
    wire [31:0] rs1_data, rs2_data;
    integer errors;

    regfile dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (we),
        .rs1_addr (rs1_addr),
        .rs2_addr (rs2_addr),
        .rd_addr  (rd_addr),
        .rd_data  (rd_data),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        errors = 0;
        rst_n = 1'b0; we = 1'b0; rs1_addr = 0; rs2_addr = 0; rd_addr = 0; rd_data = 0;
        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        // 1. Write x0 must be ignored
        @(negedge clk);
        we = 1'b1; rd_addr = 5'd0; rd_data = 32'hDEAD_BEEF; rs1_addr = 5'd0;
        #1;
        if (rs1_data !== 32'd0) begin $display("[FAIL] x0 bypass leaked"); errors = errors + 1; end
        @(posedge clk);
        #1;
        if (rs1_data !== 32'd0) begin $display("[FAIL] x0 modified"); errors = errors + 1; end

        // 2. Same-cycle WB->ID bypass on x5
        @(negedge clk);
        we = 1'b1; rd_addr = 5'd5; rd_data = 32'h1234_5678; rs1_addr = 5'd5; rs2_addr = 5'd5;
        #1;
        if (rs1_data !== 32'h1234_5678 || rs2_data !== 32'h1234_5678) begin
            $display("[FAIL] WB->ID bypass failed: rs1=0x%08x", rs1_data);
            errors = errors + 1;
        end
        @(posedge clk);

        // 3. Read stored value on next cycle
        @(negedge clk);
        we = 1'b0; rs1_addr = 5'd5;
        #1;
        if (rs1_data !== 32'h1234_5678) begin
            $display("[FAIL] Stored x5 mismatch: 0x%08x", rs1_data);
            errors = errors + 1;
        end

        if (errors == 0) $display("tb_regfile: ALL CHECKS PASSED!");
        else             $display("tb_regfile: FAILED (%0d errors)", errors);
        $finish;
    end
endmodule
