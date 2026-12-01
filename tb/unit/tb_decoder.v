`timescale 1ns/1ps
`include "rv_defs.vh"

module tb_decoder;
    reg  [31:0] instr = 0;
    // Decoder outputs
    wire [6:0] opcode;
    wire [4:0] rd, rs1, rs2;
    wire [2:0] funct3;
    wire [6:0] funct7;
    wire [3:0] alu_ctrl;
    wire       illegal;
    // Control outputs
    wire reg_write, mem_read, mem_write;
    wire [1:0] wb_sel, alu_src_a;
    wire alu_src_b;
    wire [2:0] imm_sel;
    wire branch, jal, jalr, custom_en, legal;

    integer errors = 0;
    integer tests  = 0;

    rv_decoder u_dec (
        .instr(instr), .opcode(opcode), .rd(rd), .funct3(funct3),
        .rs1(rs1), .rs2(rs2), .funct7(funct7),
        .alu_ctrl(alu_ctrl), .illegal(illegal)
    );

    rv_control u_ctl (
        .opcode(opcode), .funct3(funct3), .funct7(funct7),
        .reg_write(reg_write), .mem_read(mem_read), .mem_write(mem_write),
        .wb_sel(wb_sel), .alu_src_a(alu_src_a), .alu_src_b(alu_src_b),
        .imm_sel(imm_sel), .branch(branch), .jal(jal), .jalr(jalr),
        .custom_en(custom_en), .legal(legal)
    );

    task chk;
        input [31:0] got, exp;
        input [255:0] name;
        begin
            tests = tests + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s]: got 0x%08h exp 0x%08h", name, got, exp);
            end
        end
    endtask

    wire [15:0] ctl_bundle = {legal, custom_en, jalr, jal, branch,
                              imm_sel[2:0], alu_src_b, alu_src_a[1:0],
                              wb_sel[1:0], mem_write, mem_read, reg_write};

    initial begin
        $dumpfile("build/decoder.vcd");
        $dumpvars(0, tb_decoder);

        // 1) I-type: 0x00500093 = addi x1,x0,5
        instr = 32'h00500093; #1;
        chk({25'd0, opcode}, {25'd0, `OP_IMM}, "addi: opcode");
        chk({27'd0, rd}, {27'd0, 5'd1}, "addi: rd");
        chk({29'd0, rs1}, {29'd0, 5'd0}, "addi: rs1");
        chk({29'd0, funct3}, {29'd0, 3'b000}, "addi: funct3");
        chk({28'd0, alu_ctrl},{28'd0, `ALU_ADD}, "addi: alu_ctrl");
        
        chk({16'd0, ctl_bundle},
            {16'd0,
             1'b1, 1'b0, 1'b0, 1'b0, 1'b0,   // legal,custom,jalr,jal,branch
             `IMM_I,                          // imm_sel (3b)
             1'b1, 2'd0,                      // alu_src_b, alu_src_a (2b)
             `WB_ALU,                         // wb_sel (2b)
             1'b0, 1'b0, 1'b1},               // mem_write, mem_read, reg_write
            "addi: ctl bundle");

        // 2) R-type: 0x002081B3 = add x3,x1,x2
        instr = 32'h002081B3; #1;
        chk({25'd0, opcode}, {25'd0, `OP_REG},    "add: opcode");
        chk({29'd0, rs1},    {29'd0, 5'd1},       "add: rs1");
        chk({29'd0, rs2},    {29'd0, 5'd2},       "add: rs2");
        chk({27'd0, rd},     {27'd0, 5'd3},       "add: rd");
        chk({28'd0, alu_ctrl},{28'd0, `ALU_ADD},  "add: alu_ctrl");
        chk({16'd0, ctl_bundle},
            {16'd0,
             1'b1, 1'b0, 1'b0, 1'b0, 1'b0,
             `IMM_I, 1'b0, 2'd0,
             `WB_ALU, 1'b0, 1'b0, 1'b1},
            "add: ctl bundle");

        // 3) R-type: 0x402081B3 = sub x3,x1,x2  (funct7[5]=1)
        instr = 32'h402081B3; #1;
        chk({28'd0, alu_ctrl},{28'd0, `ALU_SUB},  "sub: alu_ctrl");

        // 4) R-type: 0x0020A1B3 = slt x3,x1,x2  (funct3=010)
        instr = 32'h0020A1B3; #1;
        chk({28'd0, alu_ctrl},{28'd0, `ALU_SLT},  "slt: alu_ctrl");

        // 5) LUI: 0x123450B7 = lui x1, 0x12345
        //    alu=PASSB, alu_src_a=zero, alu_src_b=imm, imm=U, wb=ALU, reg_write=1
        instr = 32'h123450B7; #1;
        chk({25'd0, opcode}, {25'd0, `OP_LUI},    "lui: opcode");
        chk({28'd0, alu_ctrl},{28'd0, `ALU_PASSB}, "lui: alu_ctrl");
        chk({16'd0, ctl_bundle},
            {16'd0,
             1'b1, 1'b0, 1'b0, 1'b0, 1'b0,
             `IMM_U, 1'b1, 2'd2,
             `WB_ALU, 1'b0, 1'b0, 1'b1},
            "lui: ctl bundle");

        // 6) LOAD: 0x00002203 = lw x4, 0(x0)
        //    alu=ADD, mem_read=1, wb=MEM, alu_src_b=imm, imm=I, reg_write=1
        instr = 32'h00002203; #1;
        chk({25'd0, opcode}, {25'd0, `OP_LOAD},    "lw: opcode");
        chk({27'd0, rd},     {27'd0, 5'd4},        "lw: rd");
        chk({28'd0, alu_ctrl},{28'd0, `ALU_ADD},   "lw: alu_ctrl");
        chk({16'd0, ctl_bundle},
            {16'd0,
             1'b1, 1'b0, 1'b0, 1'b0, 1'b0,
             `IMM_I, 1'b1, 2'd0,
             `WB_MEM, 1'b0, 1'b1, 1'b1},
            "lw: ctl bundle");

        // 7) STORE: 0x00302023 = sw x3, 0(x0)
        //    mem_write=1, reg_write=0, alu_src_b=imm, imm=S
        instr = 32'h00302023; #1;
        chk({25'd0, opcode}, {25'd0, `OP_STORE},   "sw: opcode");
        chk({16'd0, ctl_bundle},
            {16'd0,
             1'b1, 1'b0, 1'b0, 1'b0, 1'b0,
             `IMM_S, 1'b1, 2'd0,
             `WB_ALU, 1'b1, 1'b0, 1'b0},
            "sw: ctl bundle");

        // 8) BRANCH: 0x00418463 = beq x3,x4,done
        //    branch=1, reg_write=0, alu_src_b=rs2, imm=B
        instr = 32'h00418463; #1;
        chk({25'd0, opcode}, {25'd0, `OP_BRANCH},  "beq: opcode");
        chk({28'd0, alu_ctrl},{28'd0, `ALU_SUB},   "beq: alu_ctrl");
        chk({16'd0, ctl_bundle},
            {16'd0,
             1'b1, 1'b0, 1'b0, 1'b0, 1'b1,
             `IMM_B, 1'b0, 2'd0,
             `WB_ALU, 1'b0, 1'b0, 1'b0},
            "beq: ctl bundle");

        // 9) JAL: 0x008000EF = jal x1, +8
        //    jal=1, reg_write=1, wb=PC4, imm=J
        instr = 32'h008000EF; #1;
        chk({25'd0, opcode}, {25'd0, `OP_JAL},     "jal: opcode");
        chk({27'd0, rd},     {27'd0, 5'd1},        "jal: rd");
        chk({16'd0, ctl_bundle},
            {16'd0,
             1'b1, 1'b0, 1'b0, 1'b1, 1'b0,
             `IMM_J, 1'b1, 2'd0,
             `WB_PC4, 1'b0, 1'b0, 1'b1},
            "jal: ctl bundle");

        // 10) JALR: jalr x1, 0(x2)  — verify with toolchain word
        instr = 32'h000100E7; #1;
        chk({25'd0, opcode}, {25'd0, `OP_JALR},    "jalr: opcode");
        chk({16'd0, ctl_bundle},
            {16'd0,
             1'b1, 1'b0, 1'b1, 1'b0, 1'b0,
             `IMM_I, 1'b1, 2'd0,
             `WB_PC4, 1'b0, 1'b0, 1'b1},
            "jalr: ctl bundle");

        // 11) Illegal opcode: 0x00000000 (all zeros)
        instr = 32'h00000000; #1;
        chk({28'd0, alu_ctrl},{28'd0, 32'd0},      "illegal: alu_ctrl default");
        tests = tests + 1;   // count the legal check separately
        if (legal !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL [illegal: legal flag]: got 1 exp 0");
        end

        // Summary
        if (errors == 0) begin
            $display("PASS: tb_decoder — %0d/%0d tests OK", tests, tests);
        end else begin
            $display("FAIL: tb_decoder — %0d/%0d tests failed", errors, tests);
        end
        $finish;
    end
endmodule