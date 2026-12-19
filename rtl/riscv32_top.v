// ============================================================================
// File: riscv32_top.v
// Description: 32-bit RISC-V (RV32I) 5-Stage Pipelined Processor Top Module
// Stages: IF -> ID -> EX -> MEM -> WB
// Features:
//   - Full RV32I base integer ISA (37 instructions)
//   - EX/MEM and MEM/WB data forwarding + WB->ID register file bypass
//   - Load-use hazard detection with 1-cycle stall bubble
//   - Branch & jump resolution in EX with automatic IF/ID and ID/EX flush
//   - Byte-addressable data memory (LB/LH/LW/LBU/LHU/SB/SH/SW)
// ============================================================================

`include "rv32i_defs.vh"

module riscv32_top #(
    parameter IMEM_DEPTH     = 1024,
    parameter DMEM_BYTES     = 4096,
    parameter IMEM_HEX_FILE  = "programs/program.hex"
) (
    input  wire        clk,
    input  wire        rst_n,

    // Debug / verification observability ports
    output wire [31:0] pc_out,
    output wire [31:0] inst_out,
    output wire [31:0] alu_result_out,
    output wire        wb_we_out,
    output wire [4:0]  wb_rd_out,
    output wire [31:0] wb_data_out
);

    // ========================================================================
    // Hazard & Forwarding Control Signals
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
    reg  [31:0] pc_reg;
    wire [31:0] if_pc_plus4 = pc_reg + 32'd4;
    wire [31:0] if_inst;
    wire        ex_take_branch;
    wire [31:0] ex_target_pc;

    wire [31:0] pc_next = ex_take_branch ? ex_target_pc :
                          stall_if       ? pc_reg       :
                                           if_pc_plus4;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc_reg <= 32'd0;
        end else begin
            pc_reg <= pc_next;
        end
    end

    inst_mem #(
        .DEPTH    (IMEM_DEPTH),
        .HEX_FILE (IMEM_HEX_FILE)
    ) u_imem (
        .addr (pc_reg),
        .inst (if_inst)
    );

    // ========================================================================
    // IF/ID Pipeline Register
    // ========================================================================
    reg [31:0] id_pc;
    reg [31:0] id_pc_plus4;
    reg [31:0] id_inst;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_pc       <= 32'd0;
            id_pc_plus4 <= 32'd0;
            id_inst     <= `INST_NOP;
        end else if (flush_id) begin
            id_pc       <= 32'd0;
            id_pc_plus4 <= 32'd0;
            id_inst     <= `INST_NOP;
        end else if (!stall_id) begin
            id_pc       <= pc_reg;
            id_pc_plus4 <= if_pc_plus4;
            id_inst     <= if_inst;
        end
    end

    // ========================================================================
    // STAGE 2: INSTRUCTION DECODE (ID)
    // ========================================================================
    wire [6:0] id_opcode = id_inst[6:0];
    wire [4:0] id_rd     = id_inst[11:7];
    wire [2:0] id_funct3 = id_inst[14:12];
    wire [4:0] id_rs1    = id_inst[19:15];
    wire [4:0] id_rs2    = id_inst[24:20];
    wire [6:0] id_funct7 = id_inst[31:25];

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
    wire        id_uses_rs1;
    wire        id_uses_rs2;

    control_unit u_ctrl (
        .opcode     (id_opcode),
        .funct3     (id_funct3),
        .funct7     (id_funct7),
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
        .uses_rs1   (id_uses_rs1),
        .uses_rs2   (id_uses_rs2)
    );

    wire [31:0] id_imm;
    imm_gen u_imm_gen (
        .inst (id_inst),
        .imm  (id_imm)
    );

    // WB signals declared here for register file connection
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
    // ID/EX Pipeline Register
    // ========================================================================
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

    reg [31:0] ex_pc;
    reg [31:0] ex_pc_plus4;
    reg [31:0] ex_rs1_data;
    reg [31:0] ex_rs2_data;
    reg [31:0] ex_imm;
    reg [4:0]  ex_rs1;
    reg [4:0]  ex_rs2;
    reg [4:0]  ex_rd;
    reg [2:0]  ex_funct3;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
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
            ex_pc         <= 32'd0;
            ex_pc_plus4   <= 32'd0;
            ex_rs1_data   <= 32'd0;
            ex_rs2_data   <= 32'd0;
            ex_imm        <= 32'd0;
            ex_rs1        <= 5'd0;
            ex_rs2        <= 5'd0;
            ex_rd         <= 5'd0;
            ex_funct3     <= 3'd0;
        end else if (flush_ex) begin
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
            ex_pc         <= 32'd0;
            ex_pc_plus4   <= 32'd0;
            ex_rs1_data   <= 32'd0;
            ex_rs2_data   <= 32'd0;
            ex_imm        <= 32'd0;
            ex_rs1        <= 5'd0;
            ex_rs2        <= 5'd0;
            ex_rd         <= 5'd0;
            ex_funct3     <= 3'd0;
        end else begin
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
            ex_pc         <= id_pc;
            ex_pc_plus4   <= id_pc_plus4;
            ex_rs1_data   <= id_rs1_data;
            ex_rs2_data   <= id_rs2_data;
            ex_imm        <= id_imm;
            ex_rs1        <= id_rs1;
            ex_rs2        <= id_rs2;
            ex_rd         <= id_rd;
            ex_funct3     <= id_funct3;
        end
    end

    // ========================================================================
    // STAGE 3: EXECUTE (EX)
    // ========================================================================
    reg         mem_reg_write;
    reg  [4:0]  mem_rd;
    wire [31:0] mem_fwd_data;

    // Forwarding muxes for rs1 and rs2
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

    // ALU operand selection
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

    // Branch evaluation and jump/branch target computation
    wire ex_branch_cond;
    branch_unit u_branch (
        .rs1_val (fwd_a_val),
        .rs2_val (fwd_b_val),
        .funct3  (ex_funct3),
        .taken   (ex_branch_cond)
    );

    assign ex_take_branch = ex_jump | ex_jalr | (ex_branch & ex_branch_cond);
    assign ex_target_pc   = ex_jalr ? ((fwd_a_val + ex_imm) & ~32'd1) :
                                      (ex_pc + ex_imm);

    // Hazard Detection & Forwarding Unit
    hazard_unit u_hazard (
        .ex_rs1         (ex_rs1),
        .ex_rs2         (ex_rs2),
        .mem_rd         (mem_rd),
        .mem_reg_write  (mem_reg_write),
        .wb_rd          (wb_rd),
        .wb_reg_write   (wb_reg_write),
        .id_rs1         (id_rs1),
        .id_rs2         (id_rs2),
        .id_uses_rs1    (id_uses_rs1),
        .id_uses_rs2    (id_uses_rs2),
        .ex_rd          (ex_rd),
        .ex_mem_read    (ex_mem_read),
        .ex_take_branch (ex_take_branch),
        .forward_a      (forward_a),
        .forward_b      (forward_b),
        .stall_if       (stall_if),
        .stall_id       (stall_id),
        .flush_id       (flush_id),
        .flush_ex       (flush_ex)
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
            mem_reg_write  <= ex_reg_write;
            mem_mem_read   <= ex_mem_read;
            mem_mem_write  <= ex_mem_write;
            mem_mem_to_reg <= ex_mem_to_reg;
            mem_jump       <= ex_jump;
            mem_jalr       <= ex_jalr;
            mem_pc_plus4   <= ex_pc_plus4;
            mem_alu_result <= ex_alu_result;
            mem_store_data <= fwd_b_val; // Forwarded store value
            mem_rd         <= ex_rd;
            mem_funct3     <= ex_funct3;
        end
    end

    // ========================================================================
    // STAGE 4: MEMORY ACCESS (MEM)
    // ========================================================================
    wire [31:0] mem_read_data;

    // Value forwarded from EX/MEM to EX (handles JAL/JALR link address too)
    assign mem_fwd_data = (mem_jump | mem_jalr) ? mem_pc_plus4 : mem_alu_result;

    data_mem #(
        .DEPTH_BYTES (DMEM_BYTES)
    ) u_dmem (
        .clk        (clk),
        .mem_read   (mem_mem_read),
        .mem_write  (mem_mem_write),
        .funct3     (mem_funct3),
        .addr       (mem_alu_result),
        .write_data (mem_store_data),
        .read_data  (mem_read_data)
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
            wb_reg_write  <= 1'b0;
            wb_mem_to_reg <= 1'b0;
            wb_jump       <= 1'b0;
            wb_jalr       <= 1'b0;
            wb_pc_plus4   <= 32'd0;
            wb_alu_result <= 32'd0;
            wb_mem_data   <= 32'd0;
            wb_rd         <= 5'd0;
        end else begin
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

    // Debug / observability outputs
    assign pc_out         = pc_reg;
    assign inst_out       = if_inst;
    assign alu_result_out = ex_alu_result;
    assign wb_we_out      = wb_reg_write;
    assign wb_rd_out      = wb_rd;
    assign wb_data_out    = wb_data;

endmodule
