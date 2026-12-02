`timescale 1ns/1ps
module tb_imem;
    reg [31:0] addr;
    wire [31:0] instr, single_instr;
    wire fault, single_fault;
    wire [31:0] large_instr;
    wire large_fault;
    integer tests = 0;
    rv_imem #(.MEM_WORDS(3), .BASE_ADDR(32'h1000)) dut
        (.addr(addr), .instr(instr), .fault(fault));
    rv_imem #(.MEM_WORDS(1), .BASE_ADDR(32'hfffffffc)) single
        (.addr(addr), .instr(single_instr), .fault(single_fault));
    rv_imem #(.MEM_WORDS(16385), .BASE_ADDR(32'h1000)) large_mem
        (.addr(addr), .instr(large_instr), .fault(large_fault));
    task check(input [31:0] a, expected, input bad);
        begin
            addr = a; #1; tests = tests + 1;
            if (instr !== expected || fault !== bad)
                $fatal(1, "IMEM addr=%h instr=%h fault=%b", a, instr, fault);
        end
    endtask
    initial begin
        #1;
        check(32'h1000, 32'h13, 0);
        dut.mem[0] = 32'h11111111;
        dut.mem[2] = 32'h33333333;
        check(32'h1008, 32'h33333333, 0);
        check(32'h1000, 32'h11111111, 0);
        check(32'h100c, 0, 1); check(32'h0ffc, 0, 1);
        check(32'h11000, 0, 1); check(0, 0, 1);
        check(32'h1001, 0, 1); check(32'h1002, 0, 1); check(32'h1003, 0, 1);
        addr = 32'hfffffffc; #1; tests = tests + 1;
        if (single_fault !== 0 || single_instr !== 32'h13) $fatal(1, "One-word high IMEM");
        addr = 0; #1; tests = tests + 1;
        if (single_fault !== 1 || single_instr !== 0) $fatal(1, "IMEM wraparound");
        large_mem.mem[0]=32'haaaaaaaa;
        large_mem.mem[16384]=32'hbbbbbbbb;
        addr=32'h11000; #1; tests=tests+1;
        if(large_instr !== 32'hbbbbbbbb || large_fault !== 0) $fatal(1,"IMEM index above 14 bits");
        addr=32'h1000; #1; tests=tests+1;
        if(large_instr !== 32'haaaaaaaa || large_fault !== 0) $fatal(1,"IMEM large base");
        addr=32'h11004; #1; tests=tests+1;
        if(large_instr !== 0 || large_fault !== 1) $fatal(1,"IMEM large boundary");
        $display("PASS: tb_imem (%0d checks)", tests); $finish;
    end
    initial begin #1000; $fatal(1, "IMEM timeout"); end
endmodule
