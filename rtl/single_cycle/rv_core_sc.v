`default_nettype none
`include "rv_defs.vh"

module rv_core_sc #(
    parameter IMEM_WORDS = 16384,
    parameter DMEM_WORDS = 16384,
    parameter IMEM_INIT  = ""
) (
    input wire clk,
    input wire rst,
    output wire [31:0] pc_dbg,
    output wire [31:0] instr_dbg,
    output wire ecall_dbg,
    output wire illegal_dbg
);

    // PC
    wire [31:0] pc;
    wire [31:0] next_pc;
    assign pc_dbg = pc;

    rv_pc u_pc (.clk(clk), .rst(rst), .next_pc(next_pc), .pc(pc));

    // IMEM
    wire [31:0] instr;
    assign instr_dbg = instr;
    rv_imem #(.MEM_WORDS(IMEM_WORDS), .INIT_FILE(IMEM_INIT)) u_imem (
        .addr(pc), .instr(instr)
    );

    // Decoder
    wire [6:0] opcode, funct7;
    wire [4:0] rd, rs1, rs2;
    wire [2:0] funct3;
    wire [3:0] alu_ctrl;
    wire illegal;

    rv_decoder u_dec (
        .instr(instr), .opcode(opcode), .rd(rd), .funct3(funct3),
        .rs1(rs1), .rs2(rs2), .funct7(funct7),
        .alu_ctrl(alu_ctrl), .illegal(illegal)
    );

    // Control
    wire reg_write, mem_read, mem_write, alu_src_b;
    wire [1:0] wb_sel, alu_src_a;
    wire [2:0] imm_sel;
    wire branch, jal, jalr, custom_en, legal;

    rv_control u_ctl (
        .opcode(opcode), .funct3(funct3), .funct7(funct7),
        .reg_write(reg_write), .mem_read(mem_read), .mem_write(mem_write),
        .wb_sel(wb_sel), .alu_src_a(alu_src_a), .alu_src_b(alu_src_b),
        .imm_sel(imm_sel), .branch(branch), .jal(jal), .jalr(jalr),
        .custom_en(custom_en), .legal(legal)
    );

    // ECALL/EBREAK: opcode==OP_SYSTEM
    assign ecall_dbg   = (opcode == `OP_SYSTEM);
    assign illegal_dbg = ~legal | illegal;

    // Register File 
    wire [31:0] rd1, rd2, wb_data;
    rv_regfile u_rf (
        .clk(clk), .rst(rst),
        .rs1(rs1), .rs2(rs2), .rd1(rd1), .rd2(rd2),
        .reg_write(reg_write), .rd(rd), .wd(wb_data)
    );

    // Immediate Generator
    wire [31:0] imm;
    rv_imm_gen u_imm (
        .instr(instr), .imm_sel(imm_sel), .imm(imm)
    );

    // ALU operand mux
    reg  [31:0] alu_a, alu_b;
    always @(*) begin
        case (alu_src_a)
            2'd0: alu_a = rd1;
            2'd1: alu_a = pc;
            2'd2: alu_a = 32'd0;
            default: alu_a = rd1;
        endcase
        alu_b = alu_src_b ? imm : rd2;
    end

    // ALU 
    wire [31:0] alu_result;
    rv_alu u_alu (
        .a(alu_a), .b(alu_b), .alu_ctrl(alu_ctrl), .result(alu_result)
    );

    // DMEM 
    wire [31:0] mem_rdata;
    rv_dmem #(.MEM_WORDS(DMEM_WORDS)) u_dmem (
        .clk(clk), .addr(alu_result), .wdata(rd2), .funct3(funct3),
        .mem_read(mem_read), .mem_write(mem_write), .rdata(mem_rdata)
    );

    // Write-back mux 
    reg [31:0] wb_mux;
    always @(*) begin
        case (wb_sel)
            `WB_ALU: wb_mux = alu_result;
            `WB_MEM: wb_mux = mem_rdata;
            `WB_PC4: wb_mux = pc + 32'd4;
            default: wb_mux = alu_result;
        endcase
    end
    assign wb_data = wb_mux;

    // Next-PC logic 
    // Branch compare derived from alu_result of SUB (rs1-rs2)
    reg branch_taken;
    always @(*) begin
        branch_taken = 1'b0;
        if (branch) begin
            case (funct3)
                3'b000: branch_taken = (rd1 == rd2); // BEQ
                3'b001: branch_taken = (rd1 != rd2); // BNE
                3'b100: branch_taken = ($signed(rd1) <  $signed(rd2));// BLT
                3'b101: branch_taken = ($signed(rd1) >= $signed(rd2));// BGE
                3'b110: branch_taken = (rd1 <  rd2); // BLTU
                3'b111: branch_taken = (rd1 >= rd2); // BGEU
                default: branch_taken = 1'b0;
            endcase
        end
    end

    wire [31:0] pc_plus4   = pc + 32'd4;
    wire [31:0] branch_tgt = pc + imm; // B-type imm
    wire [31:0] jal_tgt    = pc + imm; // J-type imm
    wire [31:0] jalr_tgt   = (rd1 + imm) & ~32'd1;  // I-type imm, LSB cleared

    assign next_pc = (branch & branch_taken) ? branch_tgt :
                     jal                      ? jal_tgt    :
                     jalr                     ? jalr_tgt   :
                                                pc_plus4;

endmodule
`default_nettype wire