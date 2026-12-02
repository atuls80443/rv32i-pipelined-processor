`timescale 1ns/1ps
`include "rv_defs.vh"

module tb_imm_gen;
    reg [31:0] instr = 0;
    reg [2:0] imm_sel = 0;
    wire [31:0] imm;

    integer errors = 0;
    integer tests  = 0;

    rv_imm_gen dut (
        .instr(instr), .imm_sel(imm_sel), .imm(imm)
    );

    task check;
        input [31:0] got, exp;
        input [127:0] name;
        begin
            tests = tests + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s]: got 0x%08h exp 0x%08h", name, got, exp);
            end
        end
    endtask

    initial begin
        $dumpfile("build/imm_gen.vcd");
        $dumpvars(0, tb_imm_gen);

        // I-type: 0x00500093 = addi x1,x0,5  → imm = 5 
        instr = 32'h00500093; 
        imm_sel = `IMM_I; 
        #1;
        check(imm, 32'h00000005, "I-type +5");

        // I-type negative: 0xFFF00093 = addi x1,x0,-1 → imm = -1
        instr = 32'hFFF00093; 
        imm_sel = `IMM_I; 
        #1;
        check(imm, 32'hFFFFFFFF, "I-type -1");

        // S-type: 0x00302023 = sw x3,0(x0) → imm = 0 
        instr = 32'h00302023; 
        imm_sel = `IMM_S; 
        #1;
        check(imm, 32'h00000000, "S-type 0");

        // S-type with offset 4: sw x3,4(x0) = 0x00302223 → imm = 4
        instr = 32'h00302223; 
        imm_sel = `IMM_S; 
        #1;
        check(imm, 32'h00000004, "S-type +4");

        // B-type: 0x00418463 = beq x3,x4,done → imm = 8 
        instr = 32'h00418463; 
        imm_sel = `IMM_B; 
        #1;
        check(imm, 32'h00000008, "B-type +8");

        // B-type negative: beq x1,x2,-4 = 0xFE208EE3 → imm = 0xFFFFFFFC
        instr = 32'hFE208EE3; 
        imm_sel = `IMM_B; 
        #1;
        check(imm, 32'hFFFFFFFC, "B-type -4");

        // U-type: 0x123450B7 = lui x1,0x12345 → imm = 0x12345000 
        instr = 32'h123450B7; 
        imm_sel = `IMM_U; 
        #1;
        check(imm, 32'h12345000, "U-type");

        // J-type: 0x008000EF = jal x1,+8 → imm = 8 
        instr = 32'h008000EF; 
        imm_sel = `IMM_J; 
        #1;
        check(imm, 32'h00000008, "J-type +8");

        // J-type negative: jal x0,-4 = 0xFFDFF06F → imm = 0xFFFFFFFC
        // instr = 32'hFFFFE06F; 
        instr = 32'hFFDFF06F;
        imm_sel = `IMM_J; 
        #1;
        check(imm, 32'hFFFFFFFC, "J-type -4");

        // Summary
        if (errors == 0) begin
            $display("PASS: tb_imm_gen - %0d/%0d tests OK", tests, tests);
        end else begin
            $fatal(1, "FAIL: tb_imm_gen - %0d/%0d tests failed", errors, tests);
        end
        $finish;
    end
endmodule
