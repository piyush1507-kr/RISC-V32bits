// ============================================================================
// File: rtl/core/riscv32_top.v
// Description: 32-Bit RISC-V (RV32I + Zicsr) 5-Stage Pipelined SoC Top Module
// Stages: IF -> ID -> EX -> MEM -> WB
// Features:
//   - Full RV32I base integer ISA + Zicsr (CSRRW/S/C/I) + M-mode traps (ECALL/EBREAK/MRET)
//   - EX/MEM & MEM/WB forwarding + WB->ID register bypass + 1-cycle load-use stall
//   - Dedicated LSU (byte-lane alignment & 4-bit write strobes)
//   - 16 KiB Unified Dual-Port RAM with hardware .text write protection (< 0x2000)
//   - MMIO UART TX peripheral at 0x1000_0000
//   - Narrowed debug I/O footprint (< 50 pins, Basys 3 xc7a35tcpg236-1 friendly)
// ============================================================================

`include "rv32i_defs.vh"

module riscv32_top #(
    parameter MEM_BYTES = `MEM_TOTAL_BYTES,
    parameter TEXT_END  = `TEXT_END_ADDR,
    parameter HEX_FILE  = "programs/test_all.hex"
) (
    input  wire        clk,
    input  wire        rst_n,

    // MMIO UART TX observability
    output wire        uart_tx_valid,
    output wire [7:0]  uart_tx_byte,

    // Basys-3 friendly narrowed debug outputs (total top I/O = 49 pins)
    output wire [15:0] pc_low_out,
    output wire        wb_we_out,
    output wire [4:0]  wb_rd_out,
    output wire [15:0] wb_data_low_out
);

    // ========================================================================
    // Hazard & Forwarding Wires
    // ========================================================================
    wire [1:0] forward_a;
    wire [1:0] forward_b;
    wire       stall_if;
    wire       stall_id;
    wire       flush_id;
    wire       flush_ex;

    // ========================================================================
    // STAGE 1: INSTRUCTION FETCH (IF)
    // ========================================================================
    wire [31:0] if_pc;
    wire [31:0] if_pc_plus4 = if_pc + 32'd4;
    wire [31:0] if_inst;
    wire        ex_redirect;
    wire [31:0] ex_target_pc;

    pc_reg u_pc (
        .clk       (clk),
        .rst_n     (rst_n),
        .stall     (stall_if),
        .redirect  (ex_redirect),
        .target_pc (ex_target_pc),
        .pc        (if_pc)
    );

    // ========================================================================
    // IF/ID Pipeline Register
    // ========================================================================
    reg        id_valid;
    reg [31:0] id_pc;
    reg [31:0] id_pc_plus4;
    reg [31:0] id_inst;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_valid    <= 1'b0;
            id_pc       <= 32'd0;
            id_pc_plus4 <= 32'd0;
            id_inst     <= `INST_NOP;
        end else if (flush_id) begin
            id_valid    <= 1'b0;
            id_pc       <= 32'd0;
            id_pc_plus4 <= 32'd0;
            id_inst     <= `INST_NOP;
        end else if (!stall_id) begin
            id_valid    <= 1'b1;
            id_pc       <= if_pc;
            id_pc_plus4 <= if_pc_plus4;
            id_inst     <= if_inst;
        end
    end

    // ========================================================================
    // STAGE 2: INSTRUCTION DECODE (ID)
    // ========================================================================
    wire [6:0]  id_opcode = id_inst[6:0];
    wire [4:0]  id_rd     = id_inst[11:7];
    wire [2:0]  id_funct3 = id_inst[14:12];
    wire [4:0]  id_rs1    = id_inst[19:15];
    wire [4:0]  id_rs2    = id_inst[24:20];
    wire [6:0]  id_funct7 = id_inst[31:25];
    wire [11:0] id_imm12  = id_inst[31:20];

    wire        id_reg_write;
    wire        id_mem_read;
    wire        id_mem_write;
    wire        id_mem_to_reg;
    wire [1:0]  id_alu_src_a;
    wire        id_alu_src_b;
    wire [3:0]  id_alu_op;
    wire        id_branch;
    wire        id_jump;
    wire        id_jalr;
    wire        id_csr_en;
    wire        id_csr_imm;
    wire        id_ecall;
    wire        id_ebreak;
    wire        id_mret;
    wire        id_uses_rs1;
    wire        id_uses_rs2;

    control_unit u_ctrl (
        .opcode     (id_opcode),
        .funct3     (id_funct3),
        .funct7     (id_funct7),
        .imm12      (id_imm12),
        .reg_write  (id_reg_write),
        .mem_read   (id_mem_read),
        .mem_write  (id_mem_write),
        .mem_to_reg (id_mem_to_reg),
        .alu_src_a  (id_alu_src_a),
        .alu_src_b  (id_alu_src_b),
        .alu_op     (id_alu_op),
        .branch     (id_branch),
        .jump       (id_jump),
        .jalr       (id_jalr),
        .csr_en     (id_csr_en),
        .csr_imm    (id_csr_imm),
        .ecall      (id_ecall),
        .ebreak     (id_ebreak),
        .mret       (id_mret),
        .uses_rs1   (id_uses_rs1),
        .uses_rs2   (id_uses_rs2)
    );

    wire [31:0] id_imm;
    imm_gen u_imm_gen (
        .inst (id_inst),
        .imm  (id_imm)
    );

    // WB signals declared ahead of Register File
    reg         wb_valid;
    reg         wb_reg_write;
    reg  [4:0]  wb_rd;
    wire [31:0] wb_data;

    wire [31:0] id_rs1_data;
    wire [31:0] id_rs2_data;

    regfile u_regfile (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (wb_reg_write),
        .rs1_addr (id_rs1),
        .rs2_addr (id_rs2),
        .rd_addr  (wb_rd),
        .rd_data  (wb_data),
        .rs1_data (id_rs1_data),
        .rs2_data (id_rs2_data)
    );

    // ========================================================================
    // ID/EX Pipeline Register (strictly separated async reset vs sync flush)
    // ========================================================================
    reg        ex_valid;
    reg        ex_reg_write;
    reg        ex_mem_read;
    reg        ex_mem_write;
    reg        ex_mem_to_reg;
    reg [1:0]  ex_alu_src_a;
    reg        ex_alu_src_b;
    reg [3:0]  ex_alu_op;
    reg        ex_branch;
    reg        ex_jump;
    reg        ex_jalr;
    reg        ex_csr_en;
    reg        ex_csr_imm;
    reg        ex_ecall;
    reg        ex_ebreak;
    reg        ex_mret;

    reg [31:0] ex_pc;
    reg [31:0] ex_pc_plus4;
    reg [31:0] ex_rs1_data;
    reg [31:0] ex_rs2_data;
    reg [31:0] ex_imm;
    reg [11:0] ex_csr_addr;
    reg [4:0]  ex_rs1;
    reg [4:0]  ex_rs2;
    reg [4:0]  ex_rd;
    reg [2:0]  ex_funct3;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_valid      <= 1'b0;
            ex_reg_write  <= 1'b0;
            ex_mem_read   <= 1'b0;
            ex_mem_write  <= 1'b0;
            ex_mem_to_reg <= 1'b0;
            ex_alu_src_a  <= `ALUSRC_A_REG;
            ex_alu_src_b  <= 1'b0;
            ex_alu_op     <= `ALU_ADD;
            ex_branch     <= 1'b0;
            ex_jump       <= 1'b0;
            ex_jalr       <= 1'b0;
            ex_csr_en     <= 1'b0;
            ex_csr_imm    <= 1'b0;
            ex_ecall      <= 1'b0;
            ex_ebreak     <= 1'b0;
            ex_mret       <= 1'b0;
            ex_pc         <= 32'd0;
            ex_pc_plus4   <= 32'd0;
            ex_rs1_data   <= 32'd0;
            ex_rs2_data   <= 32'd0;
            ex_imm        <= 32'd0;
            ex_csr_addr   <= 12'd0;
            ex_rs1        <= 5'd0;
            ex_rs2        <= 5'd0;
            ex_rd         <= 5'd0;
            ex_funct3     <= 3'd0;
        end else if (flush_ex) begin
            ex_valid      <= 1'b0;
            ex_reg_write  <= 1'b0;
            ex_mem_read   <= 1'b0;
            ex_mem_write  <= 1'b0;
            ex_mem_to_reg <= 1'b0;
            ex_alu_src_a  <= `ALUSRC_A_REG;
            ex_alu_src_b  <= 1'b0;
            ex_alu_op     <= `ALU_ADD;
            ex_branch     <= 1'b0;
            ex_jump       <= 1'b0;
            ex_jalr       <= 1'b0;
            ex_csr_en     <= 1'b0;
            ex_csr_imm    <= 1'b0;
            ex_ecall      <= 1'b0;
            ex_ebreak     <= 1'b0;
            ex_mret       <= 1'b0;
            ex_pc         <= 32'd0;
            ex_pc_plus4   <= 32'd0;
            ex_rs1_data   <= 32'd0;
            ex_rs2_data   <= 32'd0;
            ex_imm        <= 32'd0;
            ex_csr_addr   <= 12'd0;
            ex_rs1        <= 5'd0;
            ex_rs2        <= 5'd0;
            ex_rd         <= 5'd0;
            ex_funct3     <= 3'd0;
        end else begin
            ex_valid      <= id_valid;
            ex_reg_write  <= id_reg_write;
            ex_mem_read   <= id_mem_read;
            ex_mem_write  <= id_mem_write;
            ex_mem_to_reg <= id_mem_to_reg;
            ex_alu_src_a  <= id_alu_src_a;
            ex_alu_src_b  <= id_alu_src_b;
            ex_alu_op     <= id_alu_op;
            ex_branch     <= id_branch;
            ex_jump       <= id_jump;
            ex_jalr       <= id_jalr;
            ex_csr_en     <= id_csr_en;
            ex_csr_imm    <= id_csr_imm;
            ex_ecall      <= id_ecall;
            ex_ebreak     <= id_ebreak;
            ex_mret       <= id_mret;
            ex_pc         <= id_pc;
            ex_pc_plus4   <= id_pc_plus4;
            ex_rs1_data   <= id_rs1_data;
            ex_rs2_data   <= id_rs2_data;
            ex_imm        <= id_imm;
            ex_csr_addr   <= id_imm12;
            ex_rs1        <= id_rs1;
            ex_rs2        <= id_rs2;
            ex_rd         <= id_rd;
            ex_funct3     <= id_funct3;
        end
    end

    // ========================================================================
    // STAGE 3: EXECUTE (EX) — ALU, Branch, Zicsr & Trap Resolution
    // ========================================================================
    reg         mem_valid;
    reg         mem_reg_write;
    reg  [4:0]  mem_rd;
    wire [31:0] mem_fwd_data;

    reg [31:0] fwd_a_val;
    reg [31:0] fwd_b_val;

    always @(*) begin
        case (forward_a)
            `FWD_MEM: fwd_a_val = mem_fwd_data;
            `FWD_WB:  fwd_a_val = wb_data;
            default:  fwd_a_val = ex_rs1_data;
        endcase

        case (forward_b)
            `FWD_MEM: fwd_b_val = mem_fwd_data;
            `FWD_WB:  fwd_b_val = wb_data;
            default:  fwd_b_val = ex_rs2_data;
        endcase
    end

    reg [31:0] alu_in_a;
    always @(*) begin
        case (ex_alu_src_a)
            `ALUSRC_A_PC:   alu_in_a = ex_pc;
            `ALUSRC_A_ZERO: alu_in_a = 32'd0;
            default:        alu_in_a = fwd_a_val;
        endcase
    end

    wire [31:0] alu_in_b = ex_alu_src_b ? ex_imm : fwd_b_val;
    wire [31:0] ex_alu_result;

    alu u_alu (
        .a      (alu_in_a),
        .b      (alu_in_b),
        .alu_op (ex_alu_op),
        .result (ex_alu_result)
    );

    // Branch comparator
    wire ex_branch_cond;
    branch_unit u_branch (
        .rs1_val (fwd_a_val),
        .rs2_val (fwd_b_val),
        .funct3  (ex_funct3),
        .taken   (ex_branch_cond)
    );

    // Zicsr & M-mode Trap Unit (executes in EX so CSR writes take effect immediately)
    wire [31:0] csr_wdata_in = ex_csr_imm ? {27'd0, ex_rs1} : fwd_a_val;
    wire [31:0] ex_csr_rdata;
    wire [31:0] csr_mtvec;
    wire [31:0] csr_mepc;

    csr u_csr (
        .clk         (clk),
        .rst_n       (rst_n),
        .csr_addr    (ex_csr_addr),
        .funct3_lo   (ex_funct3[1:0]),
        .csr_en      (ex_csr_en),
        .ecall       (ex_ecall),
        .ebreak      (ex_ebreak),
        .mret        (ex_mret),
        .inst_retire (wb_valid),
        .pc          (ex_pc),
        .csr_wdata   (csr_wdata_in),
        .rs1_is_zero (ex_rs1 == 5'd0),
        .csr_rdata   (ex_csr_rdata),
        .mtvec       (csr_mtvec),
        .mepc        (csr_mepc)
    );

    // Unified control-flow redirect: branches, jumps, ECALL/EBREAK traps, MRET
    wire ex_take_branch = ex_jump | ex_jalr | (ex_branch & ex_branch_cond);
    wire ex_trap_taken  = ex_ecall | ex_ebreak;
    assign ex_redirect  = ex_take_branch | ex_trap_taken | ex_mret;

    assign ex_target_pc = ex_trap_taken ? csr_mtvec :
                          ex_mret       ? csr_mepc  :
                          ex_jalr       ? ((fwd_a_val + ex_imm) & ~32'd1) :
                                          (ex_pc + ex_imm);

    // EX stage writeback candidate (CSR read value overrides ALU output on CSR ops)
    wire [31:0] ex_exec_result = ex_csr_en ? ex_csr_rdata : ex_alu_result;

    // Hazard Detection & Forwarding Unit
    hazard_unit u_hazard (
        .ex_rs1        (ex_rs1),
        .ex_rs2        (ex_rs2),
        .mem_rd        (mem_rd),
        .mem_reg_write (mem_reg_write),
        .wb_rd         (wb_rd),
        .wb_reg_write  (wb_reg_write),
        .id_rs1        (id_rs1),
        .id_rs2        (id_rs2),
        .id_uses_rs1   (id_uses_rs1),
        .id_uses_rs2   (id_uses_rs2),
        .ex_rd         (ex_rd),
        .ex_mem_read   (ex_mem_read),
        .ex_redirect   (ex_redirect),
        .forward_a     (forward_a),
        .forward_b     (forward_b),
        .stall_if      (stall_if),
        .stall_id      (stall_id),
        .flush_id      (flush_id),
        .flush_ex      (flush_ex)
    );

    // ========================================================================
    // EX/MEM Pipeline Register
    // ========================================================================
    reg        mem_mem_read;
    reg        mem_mem_write;
    reg        mem_mem_to_reg;
    reg        mem_jump;
    reg        mem_jalr;
    reg [31:0] mem_pc_plus4;
    reg [31:0] mem_alu_result;
    reg [31:0] mem_store_data;
    reg [2:0]  mem_funct3;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_valid      <= 1'b0;
            mem_reg_write  <= 1'b0;
            mem_mem_read   <= 1'b0;
            mem_mem_write  <= 1'b0;
            mem_mem_to_reg <= 1'b0;
            mem_jump       <= 1'b0;
            mem_jalr       <= 1'b0;
            mem_pc_plus4   <= 32'd0;
            mem_alu_result <= 32'd0;
            mem_store_data <= 32'd0;
            mem_rd         <= 5'd0;
            mem_funct3     <= 3'd0;
        end else begin
            mem_valid      <= ex_valid;
            mem_reg_write  <= ex_reg_write;
            mem_mem_read   <= ex_mem_read;
            mem_mem_write  <= ex_mem_write;
            mem_mem_to_reg <= ex_mem_to_reg;
            mem_jump       <= ex_jump;
            mem_jalr       <= ex_jalr;
            mem_pc_plus4   <= ex_pc_plus4;
            mem_alu_result <= ex_exec_result;
            mem_store_data <= fwd_b_val;
            mem_rd         <= ex_rd;
            mem_funct3     <= ex_funct3;
        end
    end

    // ========================================================================
    // STAGE 4: MEMORY ACCESS (MEM) — LSU + Unified Dual-Port RAM + MMIO UART
    // ========================================================================
    assign mem_fwd_data = (mem_jump | mem_jalr) ? mem_pc_plus4 : mem_alu_result;

    wire        lsu_d_we;
    wire [31:0] lsu_d_addr;
    wire [31:0] lsu_d_wdata;
    wire [3:0]  lsu_d_wstrb;
    wire [31:0] mem_raw_rdata;
    wire [31:0] mem_read_data;

    lsu u_lsu (
        .mem_read  (mem_mem_read),
        .mem_write (mem_mem_write),
        .funct3    (mem_funct3),
        .addr      (mem_alu_result),
        .wdata     (mem_store_data),
        .rdata     (mem_read_data),
        .d_rdata   (mem_raw_rdata),
        .d_we      (lsu_d_we),
        .d_addr    (lsu_d_addr),
        .d_wdata   (lsu_d_wdata),
        .d_wstrb   (lsu_d_wstrb)
    );

    // MMIO Address Decode (UART TX at 0x1000_0000)
    wire is_uart_mmio = (lsu_d_addr == `UART_MMIO_ADDR);
    wire uart_we      = lsu_d_we && is_uart_mmio;
    wire ram_we       = lsu_d_we && !is_uart_mmio;

    unified_mem #(
        .MEM_BYTES (MEM_BYTES),
        .TEXT_END  (TEXT_END),
        .HEX_FILE  (HEX_FILE)
    ) u_mem (
        .clk      (clk),
        .if_addr  (if_pc),
        .if_rdata (if_inst),
        .d_we     (ram_we),
        .d_addr   (lsu_d_addr),
        .d_wdata  (lsu_d_wdata),
        .d_wstrb  (lsu_d_wstrb),
        .d_rdata  (mem_raw_rdata)
    );

    uart_sim u_uart (
        .clk  (clk),
        .we   (uart_we),
        .data (mem_store_data[7:0])
    );

    // ========================================================================
    // MEM/WB Pipeline Register
    // ========================================================================
    reg        wb_mem_to_reg;
    reg        wb_jump;
    reg        wb_jalr;
    reg [31:0] wb_pc_plus4;
    reg [31:0] wb_alu_result;
    reg [31:0] wb_mem_data;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wb_valid      <= 1'b0;
            wb_reg_write  <= 1'b0;
            wb_mem_to_reg <= 1'b0;
            wb_jump       <= 1'b0;
            wb_jalr       <= 1'b0;
            wb_pc_plus4   <= 32'd0;
            wb_alu_result <= 32'd0;
            wb_mem_data   <= 32'd0;
            wb_rd         <= 5'd0;
        end else begin
            wb_valid      <= mem_valid;
            wb_reg_write  <= mem_reg_write;
            wb_mem_to_reg <= mem_mem_to_reg;
            wb_jump       <= mem_jump;
            wb_jalr       <= mem_jalr;
            wb_pc_plus4   <= mem_pc_plus4;
            wb_alu_result <= mem_alu_result;
            wb_mem_data   <= mem_read_data;
            wb_rd         <= mem_rd;
        end
    end

    // ========================================================================
    // STAGE 5: WRITE BACK (WB)
    // ========================================================================
    assign wb_data = (wb_jump | wb_jalr) ? wb_pc_plus4 :
                     wb_mem_to_reg       ? wb_mem_data :
                                           wb_alu_result;

    // Top-level outputs (compact Basys-3 friendly pinout)
    assign uart_tx_valid   = uart_we;
    assign uart_tx_byte    = mem_store_data[7:0];
    assign pc_low_out      = if_pc[15:0];
    assign wb_we_out       = wb_reg_write;
    assign wb_rd_out       = wb_rd;
    assign wb_data_low_out = wb_data[15:0];

endmodule
