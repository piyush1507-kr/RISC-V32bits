// ============================================================================
// File: rtl/core/control_unit.v
// Description: Main Instruction Decoder for RV32I + Zicsr + M-Mode Traps
// ============================================================================

`include "rv32i_defs.vh"

module control_unit (
    input  wire [6:0]  opcode,
    input  wire [2:0]  funct3,
    input  wire [6:0]  funct7,
    input  wire [11:0] imm12,
    output reg         reg_write,
    output reg         mem_read,
    output reg         mem_write,
    output reg         mem_to_reg,
    output reg  [1:0]  alu_src_a,
    output reg         alu_src_b,
    output reg  [3:0]  alu_op,
    output reg         branch,
    output reg         jump,
    output reg         jalr,
    output reg         csr_en,
    output reg         csr_imm,
    output reg         ecall,
    output reg         ebreak,
    output reg         mret,
    output reg         uses_rs1,
    output reg         uses_rs2
);
    always @(*) begin
        reg_write  = 1'b0;
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        mem_to_reg = 1'b0;
        alu_src_a  = `ALUSRC_A_REG;
        alu_src_b  = 1'b0;
        alu_op     = `ALU_ADD;
        branch     = 1'b0;
        jump       = 1'b0;
        jalr       = 1'b0;
        csr_en     = 1'b0;
        csr_imm    = 1'b0;
        ecall      = 1'b0;
        ebreak     = 1'b0;
        mret       = 1'b0;
        uses_rs1   = 1'b0;
        uses_rs2   = 1'b0;

        case (opcode)
            `OPCODE_OP: begin
                reg_write = 1'b1;
                alu_src_a = `ALUSRC_A_REG;
                alu_src_b = 1'b0;
                uses_rs1  = 1'b1;
                uses_rs2  = 1'b1;
                case (funct3)
                    3'b000: alu_op = funct7[5] ? `ALU_SUB : `ALU_ADD;
                    3'b001: alu_op = `ALU_SLL;
                    3'b010: alu_op = `ALU_SLT;
                    3'b011: alu_op = `ALU_SLTU;
                    3'b100: alu_op = `ALU_XOR;
                    3'b101: alu_op = funct7[5] ? `ALU_SRA : `ALU_SRL;
                    3'b110: alu_op = `ALU_OR;
                    3'b111: alu_op = `ALU_AND;
                    default: alu_op = `ALU_ADD;
                endcase
            end

            `OPCODE_OP_IMM: begin
                reg_write = 1'b1;
                alu_src_a = `ALUSRC_A_REG;
                alu_src_b = 1'b1;
                uses_rs1  = 1'b1;
                case (funct3)
                    3'b000: alu_op = `ALU_ADD;
                    3'b001: alu_op = `ALU_SLL;
                    3'b010: alu_op = `ALU_SLT;
                    3'b011: alu_op = `ALU_SLTU;
                    3'b100: alu_op = `ALU_XOR;
                    3'b101: alu_op = funct7[5] ? `ALU_SRA : `ALU_SRL;
                    3'b110: alu_op = `ALU_OR;
                    3'b111: alu_op = `ALU_AND;
                    default: alu_op = `ALU_ADD;
                endcase
            end

            `OPCODE_LOAD: begin
                reg_write  = 1'b1;
                mem_read   = 1'b1;
                mem_to_reg = 1'b1;
                alu_src_a  = `ALUSRC_A_REG;
                alu_src_b  = 1'b1;
                alu_op     = `ALU_ADD;
                uses_rs1   = 1'b1;
            end

            `OPCODE_STORE: begin
                mem_write = 1'b1;
                alu_src_a = `ALUSRC_A_REG;
                alu_src_b = 1'b1;
                alu_op    = `ALU_ADD;
                uses_rs1  = 1'b1;
                uses_rs2  = 1'b1;
            end

            `OPCODE_BRANCH: begin
                branch   = 1'b1;
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
            end

            `OPCODE_LUI: begin
                reg_write = 1'b1;
                alu_src_a = `ALUSRC_A_ZERO;
                alu_src_b = 1'b1;
                alu_op    = `ALU_ADD;
            end

            `OPCODE_AUIPC: begin
                reg_write = 1'b1;
                alu_src_a = `ALUSRC_A_PC;
                alu_src_b = 1'b1;
                alu_op    = `ALU_ADD;
            end

            `OPCODE_JAL: begin
                reg_write = 1'b1;
                jump      = 1'b1;
            end

            `OPCODE_JALR: begin
                reg_write = 1'b1;
                jalr      = 1'b1;
                uses_rs1  = 1'b1;
            end

            `OPCODE_SYSTEM: begin
                if (funct3 == 3'b000) begin
                    if (imm12 == 12'h000)      ecall  = 1'b1;
                    else if (imm12 == 12'h001) ebreak = 1'b1;
                    else if (imm12 == 12'h302) mret   = 1'b1;
                end else begin
                    // CSRRW, CSRRS, CSRRC (funct3[2]=0) & immediate variants (funct3[2]=1)
                    csr_en    = 1'b1;
                    csr_imm   = funct3[2];
                    reg_write = 1'b1;
                    uses_rs1  = !funct3[2];
                end
            end

            default: ;
        endcase
    end
endmodule
