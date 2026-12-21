// ============================================================================
// File: rtl/core/lsu.v
// Description: 32-bit Load-Store Unit (LSU)
//              Handles byte-lane alignment, 4-bit write strobes (d_wstrb) for
//              SB/SH/SW, and signed/unsigned load extraction (LB/LBU/LH/LHU/LW).
// ============================================================================

`include "rv32i_defs.vh"

module lsu (
    input  wire        mem_read,
    input  wire        mem_write,
    input  wire [2:0]  funct3,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata,

    // Unified memory Port B interface
    input  wire [31:0] d_rdata,
    output wire        d_we,
    output wire [31:0] d_addr,
    output wire [31:0] d_wdata,
    output reg  [3:0]  d_wstrb
);
    wire [1:0]  byte_off = addr[1:0];
    wire [31:0] shifted  = d_rdata >> ({byte_off, 3'b000}); // byte_off * 8

    // Store byte-enable strobe generation
    always @(*) begin
        d_wstrb = 4'b0000;
        if (mem_write) begin
            case (funct3)
                `FUNCT3_SB: d_wstrb = 4'b0001 << byte_off;
                `FUNCT3_SH: d_wstrb = 4'b0011 << byte_off;
                `FUNCT3_SW: d_wstrb = 4'b1111;
                default:    d_wstrb = 4'b0000;
            endcase
        end
    end

    // Load sign / zero extension
    always @(*) begin
        rdata = 32'd0;
        if (mem_read) begin
            case (funct3)
                `FUNCT3_LB:  rdata = {{24{shifted[7]}},  shifted[7:0]};
                `FUNCT3_LH:  rdata = {{16{shifted[15]}}, shifted[15:0]};
                `FUNCT3_LW:  rdata = d_rdata;
                `FUNCT3_LBU: rdata = {24'd0, shifted[7:0]};
                `FUNCT3_LHU: rdata = {16'd0, shifted[15:0]};
                default:     rdata = 32'd0;
            endcase
        end
    end

    assign d_wdata = wdata << ({byte_off, 3'b000});
    assign d_we    = mem_write;
    assign d_addr  = addr;
endmodule
