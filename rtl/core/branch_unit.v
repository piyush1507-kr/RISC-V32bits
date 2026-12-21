// ============================================================================
// File: rtl/core/branch_unit.v
// Description: RV32I Branch Comparator (BEQ, BNE, BLT, BGE, BLTU, BGEU)
// ============================================================================

`include "rv32i_defs.vh"

module branch_unit (
    input  wire [31:0] rs1_val,
    input  wire [31:0] rs2_val,
    input  wire [2:0]  funct3,
    output reg         taken
);
    always @(*) begin
        case (funct3)
            `FUNCT3_BEQ:  taken = (rs1_val == rs2_val);
            `FUNCT3_BNE:  taken = (rs1_val != rs2_val);
            `FUNCT3_BLT:  taken = ($signed(rs1_val) <  $signed(rs2_val));
            `FUNCT3_BGE:  taken = ($signed(rs1_val) >= $signed(rs2_val));
            `FUNCT3_BLTU: taken = (rs1_val <  rs2_val);
            `FUNCT3_BGEU: taken = (rs1_val >= rs2_val);
            default:      taken = 1'b0;
        endcase
    end
endmodule
