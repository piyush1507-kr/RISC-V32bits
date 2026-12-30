// ============================================================================
// File: rtl/mem/unified_mem.v
// Description: 16 KiB Unified Dual-Port 32-bit RAM
//   - Port A: Word-aligned Instruction Fetch (0x0000 - 0x1FFF .text)
//   - Port B: Byte-strobed Data Read/Write (0x2000 - 0x3FFF .data / stack)
//   - Hardware .text write protection prevents stores below TEXT_END
// ============================================================================

`include "rv32i_defs.vh"

module unified_mem #(
    parameter MEM_BYTES = `MEM_TOTAL_BYTES,
    parameter TEXT_END  = `TEXT_END_ADDR,
    parameter HEX_FILE  = "programs/test_all.hex"
) (
    input  wire        clk,

    // Port A: Instruction Fetch
    input  wire [31:0] if_addr,
    output wire [31:0] if_rdata,

    // Port B: Data Memory (LSU)
    input  wire        d_we,
    input  wire [31:0] d_addr,
    input  wire [31:0] d_wdata,
    input  wire [3:0]  d_wstrb,
    output wire [31:0] d_rdata
);
    localparam DEPTH = MEM_BYTES / 4;
    localparam AW    = $clog2(DEPTH);

    reg [31:0] ram [0:DEPTH-1];
    integer i;
`ifndef SYNTHESIS
    reg [1023:0] hex_override;
`endif

    initial begin
        for (i = 0; i < DEPTH; i = i + 1) begin
            ram[i] = (i < (TEXT_END / 4)) ? `INST_NOP : 32'd0;
        end
`ifndef SYNTHESIS
        if ($value$plusargs("HEX=%s", hex_override)) begin
            $readmemh(hex_override, ram, 0, (TEXT_END / 4) - 1);
        end else
`endif
        if (HEX_FILE != "") begin
            $readmemh(HEX_FILE, ram, 0, (TEXT_END / 4) - 1);
        end
    end

    wire [AW-1:0] if_idx = if_addr[AW+1:2];
    wire [AW-1:0] d_idx  = d_addr[AW+1:2];

    wire d_in_ram   = (d_addr < MEM_BYTES);
    wire d_writable = d_in_ram && (d_addr >= TEXT_END);

    // Port A: Instruction Read
    assign if_rdata = (if_addr < MEM_BYTES) ? ram[if_idx] : `INST_NOP;

    // Port B: Data Read
    assign d_rdata = d_in_ram ? ram[d_idx] : 32'd0;

    // Port B: Synchronous Byte-Strobed Write (protected against .text overwrite)
    always @(posedge clk) begin
        if (d_we && d_writable) begin
            if (d_wstrb[0]) ram[d_idx][7:0]   <= d_wdata[7:0];
            if (d_wstrb[1]) ram[d_idx][15:8]  <= d_wdata[15:8];
            if (d_wstrb[2]) ram[d_idx][23:16] <= d_wdata[23:16];
            if (d_wstrb[3]) ram[d_idx][31:24] <= d_wdata[31:24];
        end
    end
endmodule
