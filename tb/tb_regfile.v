// ============================================================================
// File: tb/tb_regfile.v
// Description: Simple Unit Testbench for 32x32 Register File (x0 + WB bypass)
// ============================================================================

`timescale 1ns / 1ps

module tb_regfile;
    reg         clk      = 1'b0;
    reg         rst_n    = 1'b0;
    reg         we       = 1'b0;
    reg  [4:0]  rs1_addr = 5'd0;
    reg  [4:0]  rs2_addr = 5'd0;
    reg  [4:0]  rd_addr  = 5'd0;
    reg  [31:0] rd_data  = 32'd0;
    wire [31:0] rs1_data, rs2_data;
    integer     errors   = 0;

    // 1. Connect Register File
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

    // 2. Clock generator (10 ns period)
    always #5 clk = ~clk;

    // 3. Test x0 immutability, same-cycle WB->ID bypass, and normal read/write
    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        // Test 1: Writing to x0 must be ignored
        we = 1'b1; rd_addr = 5'd0; rd_data = 32'hDEAD_BEEF; rs1_addr = 5'd0;
        @(posedge clk); #1;
        if (rs1_data !== 32'd0) begin
            $display("FAIL: x0 changed to 0x%08h", rs1_data);
            errors = errors + 1;
        end

        // Test 2: Same-cycle WB->ID bypass when reading and writing x5 together
        @(negedge clk);
        we = 1'b1; rd_addr = 5'd5; rd_data = 32'h1234_5678; rs1_addr = 5'd5; rs2_addr = 5'd5;
        #1;
        if (rs1_data !== 32'h1234_5678 || rs2_data !== 32'h1234_5678) begin
            $display("FAIL: WB->ID bypass failed (got 0x%08h)", rs1_data);
            errors = errors + 1;
        end
        @(posedge clk);

        // Test 3: Read stored x5 on the next cycle with we = 0
        @(negedge clk);
        we = 1'b0; rs1_addr = 5'd5;
        #1;
        if (rs1_data !== 32'h1234_5678) begin
            $display("FAIL: Stored x5 = 0x%08h (expected 0x12345678)", rs1_data);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS: Register file checks passed!");
        else
            $display("FAIL: Register file failed with %0d error(s).", errors);

        $finish;
    end
endmodule
