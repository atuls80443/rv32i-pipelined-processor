`timescale 1ns/1ps
module tb_hello;
  reg clk = 0;
  reg rst = 1;
  reg [3:0] count = 0;

  always #5 clk = ~clk;                 // clock: 10 ns period

  always @(posedge clk) begin
    if (rst) count <= 0;
    else     count <= count + 1;
  end

  initial begin
    $dumpfile("build/hello.vcd");
    $dumpvars(0, tb_hello);
    #22 rst = 0;                        // release reset
    #200;
    if (count !== 4) $fatal(1, "Hello counter expected 4, got %0d", count);
    $display("PASS: tb_hello (1 check)");
    $finish;
  end
endmodule
