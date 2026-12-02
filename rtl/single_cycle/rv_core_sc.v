`default_nettype none
`include "rv_defs.vh"

module rv_core_sc #(
    parameter IMEM_WORDS = 16384,
    parameter DMEM_WORDS = 16384,
    parameter IMEM_INIT  = "",
    parameter [31:0] IMEM_BASE_ADDR = `IMEM_BASE,
    parameter [31:0] DMEM_BASE_ADDR = `DMEM_BASE
) (
    input wire clk,
    input wire rst,
    output wire [31:0] pc_dbg,
    output wire [31:0] instr_dbg,
    output wire ecall_dbg,
    output wire illegal_dbg,
    output wire ebreak_dbg,
    output wire fault_dbg,
    output wire halted_dbg,
    output wire [2:0] halt_cause_dbg
);

    // PC
    wire [31:0] pc;
    wire [31:0] next_pc;
    assign pc_dbg = pc;

    rv_pc u_pc (.clk(clk), .rst(rst), .next_pc(next_pc), .pc(pc));

    // IMEM
    wire [31:0] instr;
    assign instr_dbg = instr;
    wire imem_fault;
    rv_imem #(.MEM_WORDS(IMEM_WORDS), .INIT_FILE(IMEM_INIT), .BASE_ADDR(IMEM_BASE_ADDR)) u_imem (
        .addr(pc), .instr(instr), .fault(imem_fault)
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
        .opcode(opcode), .illegal(illegal),
        .reg_write(reg_write), .mem_read(mem_read), .mem_write(mem_write),
        .wb_sel(wb_sel), .alu_src_a(alu_src_a), .alu_src_b(alu_src_b),
        .imm_sel(imm_sel), .branch(branch), .jal(jal), .jalr(jalr),
        .custom_en(custom_en), .legal(legal)
    );

    // Bare-metal stop policy; no privileged trap/CSR implementation.
    reg halted;
    reg [2:0] halt_cause;
    wire is_ecall = (instr == 32'h00000073);
    wire is_ebreak = (instr == 32'h00100073);
    wire active = !rst && !halted && !imem_fault && legal;
    wire dmem_fault, target_fault;
    wire [2:0] cause_now = imem_fault ? 3'd2 :
                          !legal ? 3'd1 :
                          dmem_fault ? 3'd3 :
                          target_fault ? 3'd4 :
                          is_ecall ? 3'd5 :
                          is_ebreak ? 3'd6 : 3'd0;
    wire stop_now = (cause_now != 0);
    wire commit = active && !stop_now;
    always @(posedge clk) begin
        if (rst) begin
            halted <= 1'b0;
            halt_cause <= 3'd0;
        end else if (!halted && stop_now) begin
            halted <= 1'b1;
            halt_cause <= cause_now;
        end
    end
    assign halt_cause_dbg = rst ? 3'd0 : (halted ? halt_cause : cause_now);
    assign halted_dbg = !rst && (halted || stop_now);
    assign illegal_dbg = (halt_cause_dbg == 1);
    assign fault_dbg = (halt_cause_dbg >= 1 && halt_cause_dbg <= 4);
    assign ecall_dbg = (halt_cause_dbg == 5);
    assign ebreak_dbg = (halt_cause_dbg == 6);

    // Register File 
    wire [31:0] rd1, rd2, wb_data;
    rv_regfile u_rf (
        .clk(clk), .rst(rst),
        .rs1(rs1), .rs2(rs2), .rd1(rd1), .rd2(rd2),
        .reg_write(reg_write && commit), .rd(rd), .wd(wb_data)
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
    rv_dmem #(.MEM_WORDS(DMEM_WORDS), .BASE_ADDR(DMEM_BASE_ADDR)) u_dmem (
        .clk(clk), .addr(alu_result), .wdata(rd2), .funct3(funct3),
        // Request qualification must not depend on dmem_fault (no feedback loop).
        // rv_dmem itself suppresses invalid writes; commit suppresses failed loads.
        .mem_read(mem_read && active), .mem_write(mem_write && active),
        .rdata(mem_rdata), .fault(dmem_fault)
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
    // Explicit signed/unsigned comparisons (independent of ALU subtraction).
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

    wire redirect = (branch && branch_taken) || jal || jalr;
    wire [31:0] redirect_tgt = jalr ? jalr_tgt : (jal ? jal_tgt : branch_tgt);
    assign target_fault = active && redirect && (redirect_tgt[1:0] != 0);
    assign next_pc = (rst || halted || stop_now) ? pc :
                     (commit && redirect) ? redirect_tgt : pc_plus4;

endmodule
`default_nettype wire
