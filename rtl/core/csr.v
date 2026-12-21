// ============================================================================
// File: rtl/core/csr.v
// Description: RV32I Zicsr Unit & Machine-Mode Trap Controller
//              Supports CSRRW/CSRRS/CSRRC (+ immediate variants), ECALL,
//              EBREAK, MRET, plus mstatus, mtvec, mscratch, mepc, mcause,
//              mtval, mcycle, and minstret.
// ============================================================================

`include "rv32i_defs.vh"

module csr (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [11:0] csr_addr,
    input  wire [1:0]  funct3_lo,
    input  wire        csr_en,
    input  wire        ecall,
    input  wire        ebreak,
    input  wire        mret,
    input  wire        inst_retire,
    input  wire [31:0] pc,
    input  wire [31:0] csr_wdata,
    input  wire        rs1_is_zero,
    output reg  [31:0] csr_rdata,
    output reg  [31:0] mtvec,
    output reg  [31:0] mepc
);
    reg [31:0] mscratch;
    reg [31:0] mcause;
    reg [31:0] mtval;
    reg [31:0] mcycle;
    reg [31:0] minstret;
    reg        mie;   // mstatus[3]
    reg        mpie;  // mstatus[7]

    // mstatus: MPP = 2'b11 (M-mode, bits 12:11), MPIE (bit 7), MIE (bit 3)
    wire [31:0] mstatus = {19'd0, 2'b11, 3'd0, mpie, 3'd0, mie, 3'd0};

    // Per RISC-V Zicsr spec: CSRRS/CSRRC with rs1==x0 (or uimm==0) are read-only
    wire csr_we = csr_en && !(funct3_lo[1] && rs1_is_zero);

    reg [31:0] csr_new;
    always @(*) begin
        case (funct3_lo)
            2'b01:   csr_new = csr_wdata;               // CSRRW / CSRRWI
            2'b10:   csr_new = csr_rdata | csr_wdata;   // CSRRS / CSRRSI
            2'b11:   csr_new = csr_rdata & (~csr_wdata);// CSRRC / CSRRCI
            default: csr_new = csr_rdata;
        endcase
    end

    // Combinational CSR Read
    always @(*) begin
        case (csr_addr)
            `CSR_MSTATUS:  csr_rdata = mstatus;
            `CSR_MTVEC:    csr_rdata = mtvec;
            `CSR_MSCRATCH: csr_rdata = mscratch;
            `CSR_MEPC:     csr_rdata = mepc;
            `CSR_MCAUSE:   csr_rdata = mcause;
            `CSR_MTVAL:    csr_rdata = mtval;
            `CSR_MCYCLE:   csr_rdata = mcycle;
            `CSR_MINSTRET: csr_rdata = minstret;
            default:       csr_rdata = 32'd0;
        endcase
    end

    // Sequential CSR & Trap State Updates
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mtvec    <= 32'd0;
            mepc     <= 32'd0;
            mscratch <= 32'd0;
            mcause   <= 32'd0;
            mtval    <= 32'd0;
            mcycle   <= 32'd0;
            minstret <= 32'd0;
            mie      <= 1'b0;
            mpie     <= 1'b0;
        end else begin
            mcycle <= mcycle + 32'd1;
            if (inst_retire) begin
                minstret <= minstret + 32'd1;
            end

            if (csr_we) begin
                case (csr_addr)
                    `CSR_MSTATUS: begin
                        mie  <= csr_new[3];
                        mpie <= csr_new[7];
                    end
                    `CSR_MTVEC:    mtvec    <= {csr_new[31:2], 2'b00}; // 4-byte aligned
                    `CSR_MSCRATCH: mscratch <= csr_new;
                    `CSR_MEPC:     mepc     <= {csr_new[31:2], 2'b00};
                    `CSR_MCAUSE:   mcause   <= csr_new;
                    `CSR_MTVAL:    mtval    <= csr_new;
                    default: ;
                endcase
            end else if (ecall) begin
                mepc   <= pc;
                mcause <= `CAUSE_ECALL_M;
                mtval  <= 32'd0;
                mpie   <= mie;
                mie    <= 1'b0;
            end else if (ebreak) begin
                mepc   <= pc;
                mcause <= `CAUSE_EBREAK;
                mtval  <= pc;
                mpie   <= mie;
                mie    <= 1'b0;
            end else if (mret) begin
                mie  <= mpie;
                mpie <= 1'b1;
            end
        end
    end
endmodule
