`default_nettype none
`include "rv_defs.vh"

module rv_regfile (
    input  wire        clk,
    input  wire        rst,
    // Read ports combinational
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    output wire [31:0] rd1,
    output wire [31:0] rd2,
    // Write port synchronous
    input  wire        reg_write,
    input  wire [4:0]  rd,
    input  wire [31:0] wd
);

    reg [31:0] regs [0:31];
    integer i;

    // Synchronous write + reset
    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1)
                regs[i] <= 32'd0;
        end else if (reg_write && (rd != 5'd0)) begin
            regs[rd] <= wd;
        end
    end

    // Combinational reads x0 always 0
    assign rd1 = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rd2 = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

endmodule
`default_nettype wire