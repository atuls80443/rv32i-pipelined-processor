`timescale 1ns/1ps
`include "rv_defs.vh"

module tb_core_sc;
    reg clk = 0;
    reg rst = 1;

    wire [31:0] pc_dbg, instr_dbg;
    wire ecall_dbg, illegal_dbg;

    integer errors = 0;
    integer tests  = 0;
    integer cycles = 0;

    rv_core_sc #(
        .IMEM_WORDS(256),
        .DMEM_WORDS(67),
        .IMEM_INIT("build/smoke_word.hex")
    ) dut (
        .clk(clk), .rst(rst),
        .pc_dbg(pc_dbg), .instr_dbg(instr_dbg),
        .ecall_dbg(ecall_dbg), .illegal_dbg(illegal_dbg)
    );

    always #5 clk = ~clk;

    // Cycle counter for the "infinite jal loop" detector
    always @(posedge clk) begin
        cycles <= cycles + 1;
        if (cycles > 200) begin
            $display("TIMEOUT: >200 cycles, still running");
            $fatal(1, "Smoke timeout");
        end
    end

    task chk_reg;
        input [4:0]  r;
        input [31:0] exp;
        input [255:0] name;
        begin
            tests = tests + 1;
            if (dut.u_rf.regs[r] !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s]: x%0d = 0x%08h, expected 0x%08h",
                         name, r, dut.u_rf.regs[r], exp);
            end
        end
    endtask

    initial begin
        $dumpfile("build/core_sc.vcd");
        $dumpvars(0, tb_core_sc);

        // Reset for a few cycles
        repeat (3) @(posedge clk);
        @(negedge clk); rst = 0;

        // Run enough cycles for the smoke program to complete
        repeat (20) @(posedge clk);
        #1;

        // checks 
        // Initial instructions
        chk_reg(5'd1, 32'd5,          "addi x1,5");
        chk_reg(5'd2, 32'd7,          "addi x2,7");
        chk_reg(5'd3, 32'd12,         "add x3=x1+x2");
        chk_reg(5'd4, 32'd12,         "lw x4 <- mem[0]");
        // x5 was skipped because beq x3,x4 is taken (x3==x4==12)
        chk_reg(5'd5, 32'd0,          "beq taken -> x5 stays 0");

        // Sanity: PC should be stuck on the jal self-loop instruction
        tests = tests + 1;
        if (pc_dbg !== 32'h80000020) begin
            errors = errors + 1;
            $display("FAIL [pc in jal loop]: pc=0x%08h, expected 0x80000020", pc_dbg);
        end
        tests = tests + 1;
        if (dut.u_dmem.mem[0] !== 12 || dut.fault_dbg !== 0 || dut.halted_dbg !== 0)
            $fatal(1, "Smoke memory or fault status");

        if (errors == 0) begin
            $display("PASS: tb_core_sc - %0d/%0d tests OK", tests, tests);
        end else begin
            $fatal(1, "FAIL: tb_core_sc - %0d/%0d tests failed", errors, tests);
        end
        $finish;
    end
endmodule
