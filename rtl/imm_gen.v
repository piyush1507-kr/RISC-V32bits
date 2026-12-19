// ============================================================================
// File: imm_gen.v
// Description: RV32I Immediate Generator (I, S, B, U, J formats)
// ============================================================================

`include "rv32i_defs.vh"

module imm_gen (
    input  wire [31:0] inst,
    output reg  [31:0] imm
);
    wire [6:0] opcode = inst[6:0];

    always @(*) begin
        case (opcode)
            // I-type (OP-IMM, LOAD, JALR)
            `OPCODE_OP_IMM,
            `OPCODE_LOAD,
            `OPCODE_JALR: begin
                imm = {{20{inst[31]}}, inst[31:20]};
            end

            // S-type (STORE)
            `OPCODE_STORE: begin
                imm = {{20{inst[31]}}, inst[31:25], inst[11:7]};
            end

            // B-type (BRANCH)
            `OPCODE_BRANCH: begin
                imm = {{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};
            end

            // U-type (LUI, AUIPC)
            `OPCODE_LUI,
            `OPCODE_AUIPC: begin
                imm = {inst[31:12], 12'd0};
            end

            // J-type (JAL)
            `OPCODE_JAL: begin
                imm = {{11{inst[31]}}, inst[31], inst[19:12], inst[20], inst[30:21], 1'b0};
            end

            default: begin
                imm = 32'd0;
            end
        endcase
    end
endmodule
