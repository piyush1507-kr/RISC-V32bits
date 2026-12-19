// ============================================================================
// File: hazard_unit.v
// Description: Data Forwarding Unit + Load-Use Stall & Control Flush Unit
// ============================================================================

`include "rv32i_defs.vh"

module hazard_unit (
    // Forwarding inputs
    input  wire [4:0] ex_rs1,
    input  wire [4:0] ex_rs2,
    input  wire [4:0] mem_rd,
    input  wire       mem_reg_write,
    input  wire [4:0] wb_rd,
    input  wire       wb_reg_write,

    // Load-use hazard inputs
    input  wire [4:0] id_rs1,
    input  wire [4:0] id_rs2,
    input  wire       id_uses_rs1,
    input  wire       id_uses_rs2,
    input  wire [4:0] ex_rd,
    input  wire       ex_mem_read,

    // Control hazard input
    input  wire       ex_take_branch,

    // Outputs
    output reg  [1:0] forward_a,
    output reg  [1:0] forward_b,
    output wire       stall_if,
    output wire       stall_id,
    output wire       flush_id,
    output wire       flush_ex
);
    // EX/MEM has higher priority than MEM/WB (more recent result)
    always @(*) begin
        if (mem_reg_write && (mem_rd != 5'd0) && (mem_rd == ex_rs1)) begin
            forward_a = `FWD_MEM;
        end else if (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == ex_rs1)) begin
            forward_a = `FWD_WB;
        end else begin
            forward_a = `FWD_NONE;
        end

        if (mem_reg_write && (mem_rd != 5'd0) && (mem_rd == ex_rs2)) begin
            forward_b = `FWD_MEM;
        end else if (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == ex_rs2)) begin
            forward_b = `FWD_WB;
        end else begin
            forward_b = `FWD_NONE;
        end
    end

    // Load-use hazard detection: 1-cycle stall when EX is a LOAD needed by ID
    wire load_use_hazard;
    assign load_use_hazard = ex_mem_read && (ex_rd != 5'd0) &&
                             ((id_uses_rs1 && (ex_rd == id_rs1)) ||
                              (id_uses_rs2 && (ex_rd == id_rs2)));

    // Control transfer resolved in EX overrides stall and flushes IF/ID and ID/EX
    assign stall_if = load_use_hazard && !ex_take_branch;
    assign stall_id = load_use_hazard && !ex_take_branch;
    assign flush_id = ex_take_branch;
    assign flush_ex = load_use_hazard || ex_take_branch;
endmodule
