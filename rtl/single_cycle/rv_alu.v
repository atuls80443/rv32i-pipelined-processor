`default_nettype none
`include "rv_defs.vh"

module rv_alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_ctrl,
    output reg  [31:0] result,
    output wire        zero
);
    wire [4:0] shamt = b[4:0];          // shifts use only the low 5 bits of b

    always @(*) begin
        case (alu_ctrl)
            `ALU_ADD:   result = a + b;
            `ALU_SUB:   result = a - b;
            `ALU_SLL:   result = a << shamt;
            `ALU_SLT:   result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            `ALU_SLTU:  result = (a < b) ? 32'd1 : 32'd0;
            `ALU_XOR:   result = a ^ b;
            `ALU_SRL:   result = a >> shamt;
            `ALU_SRA:   result = $signed(a) >>> shamt;
            `ALU_OR:    result = a | b;
            `ALU_AND:   result = a & b;
            `ALU_PASSB: result = b;      // used by LUI
            default:    result = 32'd0;
        endcase
    end

    assign zero = (result == 32'd0);     // used later by branches
endmodule
`default_nettype wire