`timescale 1ns/1ps
`include "rv_defs.vh"

module tb_regfile;
    reg clk = 0;
    reg rst = 1;
    reg [4:0] rs1 = 0, rs2 = 0, rd = 0;
    reg reg_write = 0;
    reg [31:0] wd = 0;
    wire [31:0] rd1, rd2;

    integer errors = 0;
    integer tests  = 0;

    rv_regfile dut (
        .clk(clk), .rst(rst),
        .rs1(rs1), .rs2(rs2), .rd1(rd1), .rd2(rd2),
        .reg_write(reg_write), .rd(rd), .wd(wd)
    );

    always #5 clk = ~clk;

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

    task wr;
        input [4:0] r;
        input [31:0] v;
        begin
            @(negedge clk);
            reg_write = 1; rd = r; wd = v;
            @(negedge clk);
            reg_write = 0;
        end
    endtask

    initial begin
        $dumpfile("build/regfile.vcd");
        $dumpvars(0, tb_regfile);

        // Reset
        @(negedge clk); rst = 0;
        @(negedge clk);

        // Test 1: x0 hardwired to 0
        rs1 = 5'd0; #1; check(rd1, 32'd0, "x0 reads 0");

        // Test 2: write and read back
        wr(5'd1, 32'hDEADBEEF);
        rs1 = 5'd1; #1; check(rd1, 32'hDEADBEEF, "x1 readback");

        wr(5'd31, 32'h12345678);
        rs2 = 5'd31; #1; check(rd2, 32'h12345678, "x31 readback");

        // Test 3: write to x0 is ignored
        wr(5'd0, 32'hFFFFFFFF);
        rs1 = 5'd0; #1; check(rd1, 32'd0, "x0 write ignored");

        // Test 4: two-port independent read
        rs1 = 5'd1; rs2 = 5'd31; #1;
        check(rd1, 32'hDEADBEEF, "dual read rd1");
        check(rd2, 32'h12345678, "dual read rd2");

        // Test 5: multiple register writes
        wr(5'd5, 32'h00000005);
        wr(5'd6, 32'h00000006);
        wr(5'd7, 32'h00000007);
        rs1 = 5'd5; rs2 = 5'd7; #1;
        check(rd1, 32'd5, "x5 readback");
        check(rd2, 32'd7, "x7 readback");

        // Test 6: write followed by immediate read
        @(negedge clk);
        reg_write = 1; rd = 5'd10; wd = 32'hCAFEF00D;
        @(posedge clk); #1;
        reg_write = 0;
        rs1 = 5'd10; #1;
        check(rd1, 32'hCAFEF00D, "x10 post-write read");

        // Summary
        if (errors == 0) begin
            $display("PASS: tb_regfile - %0d/%0d tests OK", tests, tests);
        end else begin
            $fatal(1, "FAIL: tb_regfile - %0d/%0d tests failed", errors, tests);
        end
        $finish;
    end
endmodule
