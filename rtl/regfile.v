// ============================================================================
// File: regfile.v
// Description: 32 x 32-bit RV32I Register File with x0 hardwired to 0 and
//              internal WB-to-ID write-first forwarding bypass.
// ============================================================================

module regfile (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        we,
    input  wire [4:0]  rs1_addr,
    input  wire [4:0]  rs2_addr,
    input  wire [4:0]  rd_addr,
    input  wire [31:0] rd_data,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data
);
    reg [31:0] regs [0:31];
    integer i;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) begin
                regs[i] <= 32'd0;
            end
        end else if (we && (rd_addr != 5'd0)) begin
            regs[rd_addr] <= rd_data;
        end
    end

    // Asynchronous read with same-cycle WB->ID bypass
    assign rs1_data = (rs1_addr == 5'd0) ? 32'd0 :
                      (we && (rd_addr == rs1_addr)) ? rd_data :
                      regs[rs1_addr];

    assign rs2_data = (rs2_addr == 5'd0) ? 32'd0 :
                      (we && (rd_addr == rs2_addr)) ? rd_data :
                      regs[rs2_addr];
endmodule
