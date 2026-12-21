// ============================================================================
// File: tb/tb_print.v
// Description: End-to-End Testbench verifying ECALL -> Trap Handler -> MMIO UART
//              Expected console output: "Hello World\n"
// ============================================================================

`timescale 1ns / 1ps

module tb_print;
    reg         clk, rst_n;
    wire        uart_tx_valid;
    wire [7:0]  uart_tx_byte;
    wire [15:0] pc_low_out;
    wire        wb_we_out;
    wire [4:0]  wb_rd_out;
    wire [15:0] wb_data_low_out;

    integer cycles;
    integer char_count;

    riscv32_top #(
        .HEX_FILE ("programs/print.hex")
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

    always @(posedge clk) begin
        if (rst_n && uart_tx_valid) begin
            char_count = char_count + 1;
        end
    end

    initial begin
        cycles     = 0;
        char_count = 0;
        rst_n      = 1'b0;
        repeat (3) @(posedge clk);
        rst_n      = 1'b1;

        while ((dut.u_regfile.regs[31] !== 32'hCAFEBABE) && (cycles < 400)) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        repeat (4) @(posedge clk);

        if (dut.u_regfile.regs[31] === 32'hCAFEBABE && char_count == 12) begin
            $display("tb_print: PASS (12 UART chars via ECALL/MRET in %0d cycles)", cycles);
        end else begin
            $display("tb_print: FAIL (sentinel=0x%08x, chars=%0d)", dut.u_regfile.regs[31], char_count);
        end
        $finish;
    end
endmodule
