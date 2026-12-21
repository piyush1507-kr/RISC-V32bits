// ============================================================================
// File: rtl/include/rv32i_defs.vh
// Description: RV32I + Zicsr Opcodes, CSR Addresses, Memory Map, and Encodings
// ============================================================================

`ifndef RV32I_DEFS_VH
`define RV32I_DEFS_VH

// Memory Map Constants (16 KiB Unified RAM + MMIO UART)
`define TEXT_END_ADDR   32'h0000_2000   // 0x0000 - 0x1FFF: .text (8 KiB, write-protected)
`define DATA_BASE_ADDR  32'h0000_2000   // 0x2000 - 0x3FFF: .data / stack (8 KiB, RW)
`define MEM_TOTAL_BYTES 16384           // 16 KiB Unified Dual-Port RAM
`define UART_MMIO_ADDR  32'h1000_0000   // Simulation / MMIO UART TX Byte Register

// RV32I Base + Zicsr Opcodes (inst[6:0])
`define OPCODE_LUI      7'b0110111
`define OPCODE_AUIPC    7'b0010111
`define OPCODE_JAL      7'b1101111
`define OPCODE_JALR     7'b1100111
`define OPCODE_BRANCH   7'b1100011
`define OPCODE_LOAD     7'b0000011
`define OPCODE_STORE    7'b0100011
`define OPCODE_OP_IMM   7'b0010011
`define OPCODE_OP       7'b0110011
`define OPCODE_SYSTEM   7'b1110011

// ALU Operation Codes
`define ALU_ADD         4'b0000
`define ALU_SUB         4'b0001
`define ALU_SLL         4'b0010
`define ALU_SLT         4'b0011
`define ALU_SLTU        4'b0100
`define ALU_XOR         4'b0101
`define ALU_SRL         4'b0110
`define ALU_SRA         4'b0111
`define ALU_OR          4'b1000
`define ALU_AND         4'b1001

// ALU Operand A Source Select
`define ALUSRC_A_REG    2'b00
`define ALUSRC_A_PC     2'b01
`define ALUSRC_A_ZERO   2'b10

// Forwarding Select
`define FWD_NONE        2'b00
`define FWD_WB          2'b01
`define FWD_MEM         2'b10

// Branch funct3
`define FUNCT3_BEQ      3'b000
`define FUNCT3_BNE      3'b001
`define FUNCT3_BLT      3'b100
`define FUNCT3_BGE      3'b101
`define FUNCT3_BLTU     3'b110
`define FUNCT3_BGEU     3'b111

// Load / Store funct3
`define FUNCT3_LB       3'b000
`define FUNCT3_LH       3'b001
`define FUNCT3_LW       3'b010
`define FUNCT3_LBU      3'b100
`define FUNCT3_LHU      3'b101
`define FUNCT3_SB       3'b000
`define FUNCT3_SH       3'b001
`define FUNCT3_SW       3'b010

// Machine-Mode CSR Addresses (Zicsr)
`define CSR_MSTATUS     12'h300
`define CSR_MTVEC       12'h305
`define CSR_MSCRATCH    12'h340
`define CSR_MEPC        12'h341
`define CSR_MCAUSE      12'h342
`define CSR_MTVAL       12'h343
`define CSR_MCYCLE      12'hB00
`define CSR_MINSTRET    12'hB02

// Trap Cause Codes
`define CAUSE_EBREAK    32'd3
`define CAUSE_ECALL_M   32'd11

// NOP Instruction (ADDI x0, x0, 0)
`define INST_NOP        32'h0000_0013

`endif
