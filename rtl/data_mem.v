// ============================================================================
// File: data_mem.v
// Description: Little-Endian Byte-Addressable Data Memory supporting
//              LB, LH, LW, LBU, LHU, SB, SH, SW.
// ============================================================================

`include "rv32i_defs.vh"

module data_mem #(
    parameter DEPTH_BYTES = 4096 // 4 KB data RAM
) (
    input  wire        clk,
    input  wire        mem_read,
    input  wire        mem_write,
    input  wire [2:0]  funct3,
    input  wire [31:0] addr,
    input  wire [31:0] write_data,
    output reg  [31:0] read_data
);
    localparam ADDR_BITS = $clog2(DEPTH_BYTES);

    reg [7:0] mem [0:DEPTH_BYTES-1];
    integer i;

    initial begin
        for (i = 0; i < DEPTH_BYTES; i = i + 1) begin
            mem[i] = 8'd0;
        end
    end

    wire [ADDR_BITS-1:0] b0 = addr[ADDR_BITS-1:0];
    wire [ADDR_BITS-1:0] b1 = addr[ADDR_BITS-1:0] + 1'b1;
    wire [ADDR_BITS-1:0] b2 = addr[ADDR_BITS-1:0] + 2'd2;
    wire [ADDR_BITS-1:0] b3 = addr[ADDR_BITS-1:0] + 2'd3;

    // Synchronous write (little-endian)
    always @(posedge clk) begin
        if (mem_write) begin
            case (funct3)
                `FUNCT3_SB: begin
                    mem[b0] <= write_data[7:0];
                end
                `FUNCT3_SH: begin
                    mem[b0] <= write_data[7:0];
                    mem[b1] <= write_data[15:8];
                end
                `FUNCT3_SW: begin
                    mem[b0] <= write_data[7:0];
                    mem[b1] <= write_data[15:8];
                    mem[b2] <= write_data[23:16];
                    mem[b3] <= write_data[31:24];
                end
                default: begin
                    // No write on invalid width
                end
            endcase
        end
    end

    // Combinational read (available within MEM stage)
    wire [7:0]  r_b0 = mem[b0];
    wire [7:0]  r_b1 = mem[b1];
    wire [7:0]  r_b2 = mem[b2];
    wire [7:0]  r_b3 = mem[b3];

    always @(*) begin
        if (mem_read) begin
            case (funct3)
                `FUNCT3_LB:  read_data = {{24{r_b0[7]}}, r_b0};
                `FUNCT3_LH:  read_data = {{16{r_b1[7]}}, r_b1, r_b0};
                `FUNCT3_LW:  read_data = {r_b3, r_b2, r_b1, r_b0};
                `FUNCT3_LBU: read_data = {24'd0, r_b0};
                `FUNCT3_LHU: read_data = {16'd0, r_b1, r_b0};
                default:     read_data = 32'd0;
            endcase
        end else begin
            read_data = 32'd0;
        end
    end
endmodule
