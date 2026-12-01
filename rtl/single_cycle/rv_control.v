`default_nettype none
`include "rv_defs.vh"

module rv_control (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    // Control outputs
    output reg reg_write,
    output reg mem_read,
    output reg mem_write,
    output reg [1:0] wb_sel,
    output reg [1:0] alu_src_a,
    output reg alu_src_b,
    output reg [2:0] imm_sel,
    output reg branch,
    output reg jal,
    output reg jalr,
    output reg custom_en,
    output reg legal
);

    always @(*) begin
        // Safe defaults: NOP-like
        reg_write = 1'b0;
        mem_read  = 1'b0;
        mem_write = 1'b0;
        wb_sel    = `WB_ALU;
        alu_src_a = 2'd0;
        alu_src_b = 1'b0;
        imm_sel   = `IMM_I;
        branch    = 1'b0;
        jal       = 1'b0;
        jalr      = 1'b0;
        custom_en = 1'b0;
        legal     = 1'b1;

        case (opcode)
            `OP_LUI: begin
                reg_write = 1'b1;
                wb_sel    = `WB_ALU;
                alu_src_a = 2'd2;      // zero
                alu_src_b = 1'b1;      // imm
                imm_sel   = `IMM_U;
            end
            `OP_AUIPC: begin
                reg_write = 1'b1;
                wb_sel    = `WB_ALU;
                alu_src_a = 2'd1;      // PC
                alu_src_b = 1'b1;
                imm_sel   = `IMM_U;
            end
            `OP_JAL: begin
                reg_write = 1'b1;
                wb_sel    = `WB_PC4;
                jal       = 1'b1;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_J;
            end
            `OP_JALR: begin
                reg_write = 1'b1;
                wb_sel    = `WB_PC4;
                jalr      = 1'b1;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_I;
            end
            `OP_BRANCH: begin
                branch  = 1'b1;
                alu_src_b = 1'b0;      // rs2 (compare rs1 vs rs2)
                imm_sel = `IMM_B;
            end
            `OP_LOAD: begin
                reg_write = 1'b1;
                mem_read  = 1'b1;
                wb_sel    = `WB_MEM;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_I;
            end
            `OP_STORE: begin
                mem_write = 1'b1;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_S;
            end
            `OP_IMM: begin
                reg_write = 1'b1;
                wb_sel    = `WB_ALU;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_I;
            end
            `OP_REG: begin
                reg_write = 1'b1;
                wb_sel    = `WB_ALU;
                alu_src_b = 1'b0;      // rs2
                imm_sel   = `IMM_I;    // don't care
            end
            `OP_FENCE: begin
                // NOP
            end
            `OP_SYSTEM: begin

            end
            `OP_CUSTOM0: begin
                custom_en = 1'b1;      // reserved for later; effectively NOP for now
                reg_write = 1'b1;
                wb_sel    = `WB_ALU;
            end
            default: begin
                legal = 1'b0;
            end
        endcase
    end

endmodule
`default_nettype wire