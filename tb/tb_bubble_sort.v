// ============================================================================
// File: tb/tb_bubble_sort.v
// Description: Simple Testbench for 8-Element In-Place Bubble Sort in .data
// ============================================================================

`timescale 1ns / 1ps

module tb_bubble_sort;
    reg         clk   = 1'b0;
    reg         rst_n = 1'b0;
    wire [15:0] pc_low_out;
    wire        wb_we_out;
    wire [4:0]  wb_rd_out;
    wire [15:0] wb_data_low_out;

    integer cycles = 0;
    integer errors = 0;
    integer i;
    reg [31:0] expected [0:7];

    // 1. Connect the CPU loaded with bubble_sort.hex
    riscv32_top #(
        .HEX_FILE ("programs/bubble_sort.hex")
    ) dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .pc_low_out      (pc_low_out),
        .wb_we_out       (wb_we_out),
        .wb_rd_out       (wb_rd_out),
        .wb_data_low_out (wb_data_low_out)
    );

    // 2. Clock generator (10 ns period)
    always #5 clk = ~clk;

    // 3. Reset, run, and check sorted array at .data base (0x2000 = ram[2048])
    initial begin
        expected[0] = 3;  expected[1] = 5;  expected[2] = 7;  expected[3] = 12;
        expected[4] = 19; expected[5] = 25; expected[6] = 42; expected[7] = 88;

        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        while ((dut.u_regfile.regs[31] !== 32'hCAFEBABE) && (cycles < 1500)) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        repeat (4) @(posedge clk);

        for (i = 0; i < 8; i = i + 1) begin
            if (dut.u_mem.ram[2048 + i] !== expected[i]) begin
                $display("FAIL: arr[%0d] = %0d (expected %0d)", i, dut.u_mem.ram[2048 + i], expected[i]);
                errors = errors + 1;
            end
        end

        if (errors == 0 && dut.u_regfile.regs[31] === 32'hCAFEBABE)
            $display("PASS: Bubble sort verified in %0d cycles!", cycles);
        else
            $display("FAIL: Bubble sort failed with %0d error(s).", errors);

        $finish;
    end
endmodule
