// ============================================================================
// File: tb/tb_bubble_sort.v
// Description: End-to-End Testbench verifying In-Place Bubble Sort in .data RAM
// ============================================================================

`timescale 1ns / 1ps

module tb_bubble_sort;
    reg         clk, rst_n;
    wire        uart_tx_valid;
    wire [7:0]  uart_tx_byte;
    wire [15:0] pc_low_out;
    wire        wb_we_out;
    wire [4:0]  wb_rd_out;
    wire [15:0] wb_data_low_out;

    integer cycles, errors, i;
    reg [31:0] expected [0:7];

    riscv32_top #(
        .HEX_FILE ("programs/bubble_sort.hex")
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

    initial begin
        expected[0] = 32'd3;  expected[1] = 32'd5;
        expected[2] = 32'd7;  expected[3] = 32'd12;
        expected[4] = 32'd19; expected[5] = 32'd25;
        expected[6] = 32'd42; expected[7] = 32'd88;

        cycles = 0; errors = 0;
        rst_n  = 1'b0;
        repeat (3) @(posedge clk);
        rst_n  = 1'b1;

        while ((dut.u_regfile.regs[31] !== 32'hCAFEBABE) && (cycles < 1500)) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        repeat (4) @(posedge clk);

        // .data base = 0x2000 -> word index 2048
        for (i = 0; i < 8; i = i + 1) begin
            if (dut.u_mem.ram[2048 + i] !== expected[i]) begin
                $display("[FAIL] arr[%0d] = %0d, expected %0d", i, dut.u_mem.ram[2048 + i], expected[i]);
                errors = errors + 1;
            end else begin
                $display("[PASS] arr[%0d] = %0d", i, dut.u_mem.ram[2048 + i]);
            end
        end

        if (errors == 0 && dut.u_regfile.regs[31] === 32'hCAFEBABE) begin
            $display("tb_bubble_sort: ALL 8 ELEMENTS SORTED CORRECTLY in %0d cycles!", cycles);
        end else begin
            $display("tb_bubble_sort: FAILED (%0d errors)", errors);
        end
        $finish;
    end
endmodule
