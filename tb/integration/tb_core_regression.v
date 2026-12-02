`timescale 1ns/1ps
`include "rv_defs.vh"

module tb_core_regression;
    reg clk = 0;
    reg rst = 1;

    integer errors = 0;

    rv_core_sc #(
        .IMEM_WORDS(16384),
        .DMEM_WORDS(16384),
        .IMEM_INIT("build/isa_test.hex")
    ) dut (
        .clk(clk), .rst(rst),
        .pc_dbg(), .instr_dbg(),
        .ecall_dbg(), .illegal_dbg()
    );

    always #5 clk = ~clk;

    // Helper to check a DMEM word (using direct hierarchical access)
    // 0x80010000 - 0x80000000 = 0x10000. 0x10000 >> 2 = 16'h4000
    task chk_mem;
        input integer idx;
        input [31:0] exp;
        input [255:0] name;
        begin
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
        rst = 0;
        repeat (150) @(posedge clk);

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
        chk_mem(29, 32'h8000011C, "JAL return");
        chk_mem(31, 32'h80000134, "JALR return");

        if (errors == 0) begin 
            $display("PASS: Regression Suite — All instruction classes OK");
        end else begin 
            $display("FAIL: Regression Suite — %0d tests failed", errors);
        $finish;
    end
endmodule