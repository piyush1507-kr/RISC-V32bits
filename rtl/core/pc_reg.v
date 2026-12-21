// ============================================================================
// File: rtl/core/pc_reg.v
// Description: 32-bit Program Counter Register with Stall & Redirect Support
// ============================================================================

module pc_reg #(
    parameter RESET_PC = 32'h0000_0000
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        stall,
    input  wire        redirect,
    input  wire [31:0] target_pc,
    output reg  [31:0] pc
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= RESET_PC;
        end else if (redirect) begin
            pc <= target_pc;
        end else if (!stall) begin
            pc <= pc + 32'd4;
        end
    end
endmodule
