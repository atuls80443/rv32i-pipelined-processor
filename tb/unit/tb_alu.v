`timescale 1ns/1ps
`include "rv_defs.vh"

module tb_alu;
    reg  [31:0] a, b;
    reg  [3:0]  ctrl;
    wire [31:0] y;
    wire        z;
    integer errors = 0;
    integer total  = 0;

    rv_alu dut (.a(a), .b(b), .alu_ctrl(ctrl), .result(y), .zero(z));

    task check(input [3:0] c, input [31:0] x, input [31:0] w, input [31:0] exp, input [255:0] name);
        begin
            ctrl = c; a = x; b = w; #1;
            total = total + 1;
            if (y !== exp) begin
                errors = errors + 1;
                $display("FAIL %0s: a=%h b=%h got=%h expected=%h", name, x, w, y, exp);
            end
        end
    endtask

    task check_zero(input [3:0] c, input [31:0] x, input [31:0] w, input exp_z, input [255:0] name);
        begin
            ctrl = c; a = x; b = w; #1;
            total = total + 1;
            if (z !== exp_z) begin
                errors = errors + 1;
                $display("FAIL %0s: zero flag got=%b expected=%b", name, z, exp_z);
            end
        end
    endtask

    initial begin
        // add / sub
        check(`ALU_ADD, 32'd5,         32'd7,         32'd12,       "add");
        check(`ALU_ADD, 32'hFFFFFFFF,  32'd1,         32'd0,        "add wraps");
        check(`ALU_SUB, 32'd5,         32'd7,         32'hFFFFFFFE, "sub negative");
        check(`ALU_SUB, 32'd7,         32'd7,         32'd0,        "sub equal");
        // shifts
        check(`ALU_SLL, 32'd1,         32'd0,         32'd1,        "sll by 0");
        check(`ALU_SLL, 32'd1,         32'd1,         32'd2,        "sll by 1");
        check(`ALU_SLL, 32'd1,         32'd31,        32'h80000000, "sll by 31");
        check(`ALU_SLL, 32'd1,         32'd32,        32'd1,        "sll uses low 5 bits");
        check(`ALU_SRL, 32'h80000000,  32'd31,        32'd1,        "srl by 31");
        check(`ALU_SRL, 32'h80000000,  32'd0,         32'h80000000, "srl by 0");
        check(`ALU_SRA, 32'h80000000,  32'd0,         32'h80000000, "sra by 0");
        check(`ALU_SRL, 32'h80000000,  32'd1,         32'h40000000, "srl by 1");
        check(`ALU_SRA, 32'h80000000,  32'd31,        32'hFFFFFFFF, "sra by 31");
        check(`ALU_SRA, 32'h80000000,  32'd4,         32'hF8000000, "sra negative");
        check(`ALU_SRA, 32'h40000000,  32'd4,         32'h04000000, "sra positive");
        // comparisons
        check(`ALU_SLT,  32'hFFFFFFFF, 32'd1,         32'd1,        "slt -1 < 1");
        check(`ALU_SLT,  32'd1,        32'hFFFFFFFF,  32'd0,        "slt 1 < -1");
        check(`ALU_SLT,  32'd9,        32'd9,         32'd0,        "slt equal");
        check(`ALU_SLT,  32'h80000000, 32'h7FFFFFFF,  32'd1,        "slt min < max");
        check(`ALU_SLTU, 32'hFFFFFFFF, 32'd1,         32'd0,        "sltu big < 1");
        check(`ALU_SLTU, 32'd1,        32'hFFFFFFFF,  32'd1,        "sltu 1 < big");
        // logic
        check(`ALU_XOR, 32'hF0F0F0F0,  32'hFF00FF00,  32'h0FF00FF0, "xor");
        check(`ALU_OR,  32'hF0F0F0F0,  32'h0F0F0F0F,  32'hFFFFFFFF, "or");
        check(`ALU_AND, 32'hF0F0F0F0,  32'hFF00FF00,  32'hF000F000, "and");
        // pass b
        check(`ALU_PASSB, 32'hAAAAAAAA, 32'h12345678, 32'h12345678, "passb");
        // zero flag
        check_zero(`ALU_SUB, 32'd7, 32'd7, 1'b1, "zero set");
        check_zero(`ALU_SUB, 32'd7, 32'd6, 1'b0, "zero clear");

        if (errors == 0) $display("ALU PASS (%0d checks)", total);
        else             $fatal(1, "ALU FAIL: %0d of %0d checks failed", errors, total);
        $finish;
    end
endmodule
