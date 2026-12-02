// rv_defs.vh shared by all modules.  Include with: `include "rv_defs.vh"

// opcodes (instr[6:0]) 
`define OP_LUI     7'b0110111
`define OP_AUIPC   7'b0010111
`define OP_JAL     7'b1101111
`define OP_JALR    7'b1100111
`define OP_BRANCH  7'b1100011
`define OP_LOAD    7'b0000011
`define OP_STORE   7'b0100011
`define OP_IMM     7'b0010011
`define OP_REG     7'b0110011
`define OP_FENCE   7'b0001111
`define OP_SYSTEM  7'b1110011
`define OP_CUSTOM0 7'b0001011   // custom-0, used later for the accelerator

// ALU operation codes (alu_ctrl[3:0])
`define ALU_ADD   4'd0
`define ALU_SUB   4'd1
`define ALU_SLL   4'd2
`define ALU_SLT   4'd3
`define ALU_SLTU  4'd4
`define ALU_XOR   4'd5
`define ALU_SRL   4'd6
`define ALU_SRA   4'd7
`define ALU_OR    4'd8
`define ALU_AND   4'd9
`define ALU_PASSB 4'd10   // used by LUI

// immediate type select (imm_sel[2:0]) 
`define IMM_I 3'd0
`define IMM_S 3'd1
`define IMM_B 3'd2
`define IMM_U 3'd3
`define IMM_J 3'd4

// write-back select (wb_sel[1:0]) 
`define WB_ALU 2'd0
`define WB_MEM 2'd1
`define WB_PC4 2'd2

// forwarding select (forward_a/b[1:0]) 
`define FWD_NONE  2'd0
`define FWD_MEMWB 2'd1
`define FWD_EXMEM 2'd2

// memory map 
`define RESET_PC   32'h8000_0000
`define IMEM_BASE  32'h8000_0000
`define DMEM_BASE  32'h8001_0000
