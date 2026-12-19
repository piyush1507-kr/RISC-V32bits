// ============================================================================
// File: inst_mem.v
// Description: Parameterized 32-bit Instruction Memory (Word-Aligned ROM)
// ============================================================================

`include "rv32i_defs.vh"

module inst_mem #(
    parameter DEPTH    = 1024, // Number of 32-bit instructions (4 KB default)
    parameter HEX_FILE = "programs/program.hex"
) (
    input  wire [31:0] addr,
    output wire [31:0] inst
);
    localparam ADDR_BITS = $clog2(DEPTH);

    reg [31:0] mem [0:DEPTH-1];
    integer i;

    initial begin
        for (i = 0; i < DEPTH; i = i + 1) begin
            mem[i] = `INST_NOP;
        end
        if (HEX_FILE != "") begin
            $readmemh(HEX_FILE, mem);
        end
    end

    wire [ADDR_BITS-1:0] word_idx = addr[ADDR_BITS+1:2];
    assign inst = mem[word_idx];
endmodule
