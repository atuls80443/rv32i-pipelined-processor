`timescale 1ns/1ps
`include "rv_defs.vh"
module tb_pc;
    reg clk=0, rst=1;
    reg [31:0] next_pc=0;
    wire [31:0] pc;
    integer tests=0;
    always #5 clk=~clk;
    rv_pc dut(.clk(clk),.rst(rst),.next_pc(next_pc),.pc(pc));
    task check(input [31:0] expected);
        begin #1; tests=tests+1; if(pc !== expected) $fatal(1,"PC got=%h expected=%h",pc,expected); end
    endtask
    initial begin
        @(posedge clk); check(`RESET_PC);
        @(negedge clk); rst=0; next_pc=`RESET_PC+4; check(`RESET_PC);
        @(posedge clk); check(`RESET_PC+4);
        @(negedge clk); next_pc=32'h12345678;
        @(posedge clk); check(32'h12345678);
        @(negedge clk); rst=1; next_pc=32'hffffffff; check(32'h12345678);
        @(posedge clk); check(`RESET_PC);
        @(negedge clk); rst=0; next_pc=`RESET_PC;
        @(posedge clk); check(`RESET_PC);
        $display("PASS: tb_pc (%0d checks)",tests); $finish;
    end
    initial begin #1000; $fatal(1,"PC timeout"); end
endmodule
