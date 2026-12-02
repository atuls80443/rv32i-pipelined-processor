`timescale 1ns/1ps
`include "rv_defs.vh"
module tb_illegal;
    reg clk=0, rst=1;
    wire [31:0] pc;
    wire [2:0] cause;
    wire halted, fault, illegal, ecall, ebreak;
    integer tests=0, n;
    reg [31:0] before_regs[0:31];
    rv_core_sc #(.IMEM_WORDS(17),.DMEM_WORDS(3)) dut
        (.clk(clk),.rst(rst),.pc_dbg(pc),.instr_dbg(),.ecall_dbg(ecall),
         .illegal_dbg(illegal),.ebreak_dbg(ebreak),.fault_dbg(fault),
         .halted_dbg(halted),.halt_cause_dbg(cause));
    always #5 clk=~clk;
    task setup(input [31:0] word);
        begin
            @(negedge clk); rst=1;
            dut.u_imem.mem[0]=32'h800100b7; // lui x1, DMEM base
            dut.u_imem.mem[1]=32'h05500113; // addi x2,x0,85
            dut.u_imem.mem[2]=32'h06600193; // addi x3,x0,102
            dut.u_imem.mem[3]=word;
            dut.u_imem.mem[4]=32'h0020a023; // Store must never be reached.
            for(n=0;n<3;n=n+1) dut.u_dmem.mem[n]=32'hcafe0000+n;
            @(negedge clk); rst=0;
            repeat(3) @(posedge clk);
            #1;
            for(n=0;n<32;n=n+1) before_regs[n]=dut.u_rf.regs[n];
        end
    endtask
    task stopped(input [2:0] expected);
        begin
            tests=tests+1;
            if(cause !== expected || halted !== 1 || pc !== `RESET_PC+12)
                $fatal(1,"Stop cause=%d expected=%d pc=%h",cause,expected,pc);
            if(illegal !== (expected==1) || ecall !== (expected==5) ||
               ebreak !== (expected==6) || fault !== (expected<=4)) $fatal(1,"Debug classification");
            repeat(3) @(posedge clk);
            #1;
            if(cause !== expected || halted !== 1 || pc !== `RESET_PC+12) $fatal(1,"Halt not sticky");
            if(dut.u_ctl.custom_en !== 0 || dut.u_rf.reg_write !== 0 || dut.u_dmem.mem_write !== 0)
                $fatal(1,"Active controls after halt");
            for(n=0;n<32;n=n+1)
                if(dut.u_rf.regs[n] !== before_regs[n]) $fatal(1,"Fault changed x%0d",n);
            for(n=0;n<3;n=n+1)
                if(dut.u_dmem.mem[n] !== 32'hcafe0000+n) $fatal(1,"Fault changed memory %0d",n);
        end
    endtask
    initial begin
        setup(32'h022081b3); stopped(1); // MUL
        setup(32'h402091b3); stopped(1); // Invalid funct7 for SLL
        setup(32'h02009193); stopped(1); // Invalid SLLI
        setup(32'h0200d193); stopped(1); // Invalid SRLI
        setup(32'h000091e7); stopped(1); // Invalid JALR funct3
        setup(32'h00002263); stopped(1); // Invalid branch funct3
        setup(32'h0000b183); stopped(1); // Invalid load
        setup(32'h0020b023); stopped(1); // Invalid store
        setup(32'h0020818b); stopped(1); // Custom
        setup(32'h300091f3); stopped(1); // CSR
        setup(32'h30200073); stopped(1); // MRET
        setup(32'h00008073); stopped(1); // Malformed ECALL
        setup(32'h000000f3); stopped(1); // Malformed ECALL rd
        setup(32'h0000100f); stopped(1); // FENCE.I
        setup(32'hffffffff); stopped(1);
        setup(32'h00000073); stopped(5);
        setup(32'h00100073); stopped(6);
        setup(32'h0010a183); stopped(3); // Misaligned LW
        setup(32'h00109183); stopped(3); // Misaligned LH
        setup(32'h0010d183); stopped(3); // Misaligned LHU
        setup(32'h0020a0a3); stopped(3); // Misaligned SW
        setup(32'h002090a3); stopped(3); // Misaligned SH
        setup(32'h00c0a183); stopped(3); // First out-of-range word
        setup(32'h0020a623); stopped(3); // Out-of-range store
        setup(32'h00002183); stopped(3); // Old zero-address alias
        setup(32'h00c0a003); stopped(3); // Loads to x0 still fault
        setup(32'h002001ef); stopped(4); // JAL +2 must suppress link
        setup(32'h002001e7); stopped(4); // JALR x3,2(x0)
        setup(32'h00000163); stopped(4); // Taken BEQ +2
        setup(32'h00001163); // Not-taken BNE +2 must not fault.
        if(halted !== 0) $fatal(1,"Not-taken branch alignment");
        @(posedge clk); #1; tests=tests+1;
        if(pc !== `RESET_PC+16) $fatal(1,"Not-taken branch PC");
        setup(32'h0000100f); // Overwrite with ordinary FENCE before execution.
        @(negedge clk); dut.u_imem.mem[3]=32'h0ff0000f;
        @(posedge clk); #1; tests=tests+1;
        if(pc !== `RESET_PC+16 || halted !== 0) $fatal(1,"FENCE progress");
        setup(32'h0020a023); // Assert reset while a valid store is decoded.
        @(negedge clk); rst=1; #1;
        if(dut.u_dmem.mem_write !== 0 || dut.u_rf.reg_write !== 0) $fatal(1,"Reset write enable");
        @(posedge clk); #1; tests=tests+1;
        if(dut.u_dmem.mem[0] !== 32'hcafe0000 || pc !== `RESET_PC || cause !== 0)
            $fatal(1,"Reset store side effect");
        for(n=0;n<32;n=n+1) if(dut.u_rf.regs[n] !== 0) $fatal(1,"Reset register");
        setup(32'h00118193); // Reset while ADDI x3,x3,1 is decoded.
        @(negedge clk); rst=1; #1;
        if(dut.u_rf.reg_write !== 0) $fatal(1,"Reset decoded register write");
        @(posedge clk); #1; tests=tests+1;
        for(n=0;n<32;n=n+1) if(dut.u_rf.regs[n] !== 0) $fatal(1,"Reset ADDI side effect");
        setup(32'h000001ef); // Legal JAL +0 links to current PC+4.
        @(posedge clk); #1; tests=tests+1;
        if(dut.u_rf.regs[3] !== `RESET_PC+16 || pc !== `RESET_PC+12) $fatal(1,"JAL link");
        setup(32'h00000067); // Jump to unmapped zero, then fetch fault.
        @(posedge clk); #1; tests=tests+1;
        if(pc !== 0 || cause !== 2 || illegal !== 0) $fatal(1,"Fetch fault priority");
        repeat(2) @(posedge clk); #1;
        if(pc !== 0 || cause !== 2) $fatal(1,"Fetch halt stability");
        $display("PASS: tb_illegal (%0d scenarios)",tests); $finish;
    end
    initial begin #20000; $fatal(1,"Illegal test timeout"); end
endmodule
