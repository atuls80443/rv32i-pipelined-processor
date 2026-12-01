`default_nettype none
`include "rv_defs.vh"

module rv_pc (
    input wire clk,
    input wire rst,
    input wire [31:0] next_pc,
    output reg [31:0] pc
);

    always @(posedge clk) begin
        if (rst)
            pc <= `RESET_PC;
        else
            pc <= next_pc;
    end

endmodule
`default_nettype wire