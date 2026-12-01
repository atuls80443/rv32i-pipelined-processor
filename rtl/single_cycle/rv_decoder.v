`default_nettype none
`include "rv_defs.vh"

module rv_decoder (
    input wire [31:0] instr,
    output wire [6:0] opcode,
    output wire [4:0] rd,
    output wire [2:0] funct3,
    output wire [4:0] rs1,
    output wire [4:0] rs2,
    output wire [6:0] funct7,
    output reg  [3:0] alu_ctrl,
    output reg illegal
);

    // Field extraction
    assign opcode = instr[6:0];
    assign rd = instr[11:7];
    assign funct3 = instr[14:12];
    assign rs1 = instr[19:15];
    assign rs2 = instr[24:20];
    assign funct7 = instr[31:25];

    // ALU control decode
    always @(*) begin
        alu_ctrl = `ALU_ADD;
        illegal  = 1'b0;
        case (opcode)
            `OP_LUI:    alu_ctrl = `ALU_PASSB;
            `OP_AUIPC:  alu_ctrl = `ALU_ADD;
            `OP_JAL:    alu_ctrl = `ALU_ADD;
            `OP_JALR:   alu_ctrl = `ALU_ADD;
            `OP_BRANCH: alu_ctrl = `ALU_SUB;
            `OP_LOAD:   alu_ctrl = `ALU_ADD;
            `OP_STORE:  alu_ctrl = `ALU_ADD;
            `OP_IMM: begin
                case (funct3)
                    3'b000: alu_ctrl = `ALU_ADD;   
                    3'b010: alu_ctrl = `ALU_SLT;   
                    3'b011: alu_ctrl = `ALU_SLTU;  
                    3'b100: alu_ctrl = `ALU_XOR;   
                    3'b110: alu_ctrl = `ALU_OR;    
                    3'b111: alu_ctrl = `ALU_AND;   
                    3'b001: alu_ctrl = `ALU_SLL;   
                    3'b101: alu_ctrl = instr[30] ? `ALU_SRA : `ALU_SRL;
                    default: begin alu_ctrl = `ALU_ADD; illegal = 1'b1; end
                endcase
            end
            `OP_REG: begin
                case (funct3)
                    3'b000: alu_ctrl = funct7[5] ? `ALU_SUB : `ALU_ADD;
                    3'b001: alu_ctrl = `ALU_SLL;
                    3'b010: alu_ctrl = `ALU_SLT;
                    3'b011: alu_ctrl = `ALU_SLTU;
                    3'b100: alu_ctrl = `ALU_XOR;
                    3'b101: alu_ctrl = funct7[5] ? `ALU_SRA : `ALU_SRL;
                    3'b110: alu_ctrl = `ALU_OR;
                    3'b111: alu_ctrl = `ALU_AND;
                    default: begin alu_ctrl = `ALU_ADD; illegal = 1'b1; end
                endcase
            end
            `OP_FENCE:  alu_ctrl = `ALU_ADD;   // treated as NOP
            `OP_SYSTEM: alu_ctrl = `ALU_ADD;   // ECALL/EBREAK: stop simulation in TB
            `OP_CUSTOM0: alu_ctrl = `ALU_ADD;  // placeholder for accelerator later
            default: begin
                alu_ctrl = `ALU_ADD;
                illegal  = 1'b1;
            end
        endcase
    end

endmodule
`default_nettype wire