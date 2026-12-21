// ============================================================================
// File: rtl/periph/uart_sim.v
// Description: Simulation MMIO UART TX Console Peripheral (0x1000_0000)
// ============================================================================

module uart_sim (
    input wire       clk,
    input wire       we,
    input wire [7:0] data
);
    // synthesis translate_off
    always @(posedge clk) begin
        if (we) begin
            $write("%c", data);
        end
    end
    // synthesis translate_on
endmodule
