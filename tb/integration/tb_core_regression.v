`timescale 1ns/1ps
`include "rv_defs.vh"
`include "isa_symbols.vh"

module tb_core_regression;
    reg clk = 0;
    reg rst = 1;

    integer errors = 0;
    integer tests = 0;

    rv_core_sc #(
        .IMEM_WORDS(256),
        .DMEM_WORDS(323),
        .IMEM_INIT("build/isa_test.hex")
    ) dut (
        .clk(clk), .rst(rst),
        .pc_dbg(), .instr_dbg(),
        .ecall_dbg(), .illegal_dbg()
    );

    always #5 clk = ~clk;

    // Helper to check a DMEM word (using direct hierarchical access)
    // Signature base = DMEM base + 0x400 = word 256.
    task chk_mem;
        input integer idx;
        input [31:0] exp;
        input [255:0] name;
        begin
            tests = tests + 1;
            if (dut.u_dmem.mem[16'h0100 + idx] !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s]: mem[0x%0d] = 0x%08h, expected 0x%08h",
                        name, idx, dut.u_dmem.mem[16'h0100 + idx], exp);
            end
        end
    endtask

    initial begin
        $dumpfile("build/core_regression.vcd");
        $dumpvars(0, tb_core_regression);

        repeat (3) @(posedge clk);
        @(negedge clk); rst = 0;
        // Debug is combinational until the stopping edge: sample after settling.
        do begin @(negedge clk); #1; end while (dut.halted_dbg !== 1'b1);
        @(posedge clk); #1;
        if (dut.halt_cause_dbg !== 5) $fatal(1, "Unexpected stop cause %d", dut.halt_cause_dbg);

        // R-type 
        chk_mem(0,  22,        "ADD");
        chk_mem(1,  2,         "SUB");
        chk_mem(2,  8,         "AND");
        chk_mem(3,  14,        "OR");
        chk_mem(4,  6,         "XOR");

        // Shifts and comparisons 
        chk_mem(5,  32'hFFFFFFC0, "SLL");
        chk_mem(6,  32'h3FFFFFFC, "SRL");
        chk_mem(7,  32'hFFFFFFFC, "SRA");
        chk_mem(8,  1,            "SLT");
        chk_mem(9,  0,            "SLTU");

        // I-type 
        chk_mem(10, 32'hFFFFFFFB, "ADDI");
        chk_mem(11, 0,            "ANDI");
        chk_mem(12, 32'h000007F0, "ORI");
        chk_mem(13, 15,           "XORI");
        chk_mem(14, 1,            "SLTI");

        // Loads/Stores 
        chk_mem(16, 32'hABCDE123, "Original SW");
        chk_mem(17, 32'h00000023, "LB");
        chk_mem(18, 32'hFFFFFFAB, "LB (sign)");
        chk_mem(19, 32'h000000AB, "LBU");
        chk_mem(20, 32'hFFFFABCD, "LH (sign)");
        chk_mem(21, 32'h0000ABCD, "LHU");

        // Branches 
        chk_mem(22, 0, "BEQ");
        chk_mem(23, 0, "BNE");
        chk_mem(24, 0, "BLT");
        chk_mem(25, 0, "BGE");
        chk_mem(26, 0, "BLTU");
        chk_mem(27, 0, "BGEU");

        // JAL / JALR return PCs 
        chk_mem(28, 0, "JAL skipped store");
        chk_mem(29, `ISA_JAL_LINK, "JAL return");
        chk_mem(30, 0, "JALR skipped store");
        chk_mem(31, `ISA_JALR_LINK, "JALR return");
        chk_mem(32, 0, "SLTIU unsigned");
        chk_mem(33, 1, "SLTIU sign-extended immediate");
        chk_mem(34, 32'h80000000, "SLLI 31");
        chk_mem(35, 1, "SRLI 31");
        chk_mem(36, 32'hffffffff, "SRAI 31");
        chk_mem(37, 32'hfffffff0, "SLLI 0");
        chk_mem(38, 32'hfffffff0, "SRLI 0");
        chk_mem(39, 32'hfffffff0, "SRAI 0");
        chk_mem(40, 32'h12345000, "LUI");
        chk_mem(41, `ISA_AUIPC_SITE, "AUIPC");
        chk_mem(42, 32'habcd5523, "SB mask");
        chk_mem(43, 32'h06785523, "SH mask");
        chk_mem(44, 32'habcde123, "LW");
        chk_mem(45, 0, "x0 write ignored");
        chk_mem(46, 1, "Six not-taken branches");
        chk_mem(47, 1, "Six taken branches");
        chk_mem(48, 32'h600, "Completion after FENCE");

        if (errors == 0) begin 
            $display("PASS: tb_core_regression (%0d signature checks)", tests);
        end else begin 
            $fatal(1, "FAIL: Regression Suite - %0d tests failed", errors);
        end
        $finish;
    end
    initial begin #10000; $fatal(1, "Integration timeout"); end
endmodule
