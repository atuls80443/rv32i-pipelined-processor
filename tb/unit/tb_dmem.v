`timescale 1ns/1ps
module tb_dmem;
    reg clk = 0;
    always #5 clk = ~clk;
    reg [31:0] addr = 0, wdata = 0;
    reg [2:0] funct3 = 0;
    reg mem_read = 0, mem_write = 0;
    wire [31:0] rdata, high_data;
    wire fault, high_fault;
    wire [31:0] large_data;
    wire large_fault;
    integer tests = 0;
    integer n;
    rv_dmem #(.MEM_WORDS(3), .BASE_ADDR(32'h1000)) dut
        (.clk(clk), .addr(addr), .wdata(wdata), .funct3(funct3),
         .mem_read(mem_read), .mem_write(mem_write), .rdata(rdata), .fault(fault));
    rv_dmem #(.MEM_WORDS(1), .BASE_ADDR(32'hfffffffc)) high_mem
        (.clk(clk), .addr(addr), .wdata(wdata), .funct3(funct3),
         .mem_read(mem_read), .mem_write(mem_write), .rdata(high_data), .fault(high_fault));
    rv_dmem #(.MEM_WORDS(16385), .BASE_ADDR(32'h1000)) large_mem
        (.clk(clk), .addr(addr), .wdata(wdata), .funct3(funct3),
         .mem_read(mem_read), .mem_write(mem_write), .rdata(large_data), .fault(large_fault));
    task wr(input [31:0] a, d, input [2:0] f, input bad);
        begin
            @(negedge clk); addr=a; wdata=d; funct3=f; mem_read=0; mem_write=1;
            #1; tests=tests+1;
            if (fault !== bad) $fatal(1, "Store fault addr=%h kind=%d", a,f);
            @(negedge clk); mem_write=0;
        end
    endtask
    task rd(input [31:0] a, input [2:0] f, input [31:0] expected, input bad);
        begin
            @(negedge clk); addr=a; funct3=f; mem_read=1; mem_write=0;
            #1; tests=tests+1;
            if (fault !== bad || rdata !== expected)
                $fatal(1, "Load addr=%h kind=%d got=%h expected=%h fault=%b", a,f,rdata,expected,fault);
            @(negedge clk); mem_read=0;
        end
    endtask
    initial begin
        rd(32'h1000,2,0,0);
        wr(32'h1000,32'h80ff7f01,2,0);
        rd(32'h1000,0,1,0); rd(32'h1001,0,127,0);
        rd(32'h1002,0,32'hffffffff,0); rd(32'h1003,0,32'hffffff80,0);
        rd(32'h1002,4,255,0); rd(32'h1003,4,128,0);
        rd(32'h1000,1,32'h7f01,0); rd(32'h1002,1,32'hffff80ff,0);
        rd(32'h1002,5,32'h80ff,0);
        for(n=0;n<4;n=n+1) wr(32'h1000+n,32'haa+n,0,0);
        rd(32'h1000,2,32'hadacabaa,0);
        wr(32'h1000,32'h1234,1,0); wr(32'h1002,32'hfedc,1,0);
        rd(32'h1000,2,32'hfedc1234,0);
        wr(32'h1008,32'h12345678,2,0); rd(32'h1008,2,32'h12345678,0);
        wr(32'h100b,32'h80,0,0); rd(32'h100b,0,32'hffffff80,0);
        wr(32'h100a,32'habcd,1,0); rd(32'h100a,5,32'habcd,0);
        for(n=1;n<4;n=n+1) begin wr(32'h1000+n,0,2,1); rd(32'h1000+n,2,0,1); end
        wr(32'h1001,0,1,1); rd(32'h1001,1,0,1); rd(32'h1003,5,0,1);
        wr(32'h100c,0,2,1); rd(32'h100c,2,0,1);
        wr(32'h0ffc,0,2,1); rd(32'h0fff,0,0,1);
        wr(32'h11000,0,2,1); rd(32'h11000,2,0,1);
        wr(0,0,2,1); rd(0,2,0,1);
        for(n=3;n<8;n=n+1) wr(32'h1000,0,n,1);
        rd(32'h1000,3,0,1); rd(32'h1000,6,0,1); rd(32'h1000,7,0,1);
        rd(32'h1000,2,32'hfedc1234,0); rd(32'h1008,2,32'habcd5678,0);
        @(negedge clk); addr=32'h1000; funct3=2; mem_read=1; mem_write=1;
        #1; tests=tests+1; if(fault !== 1 || rdata !== 0) $fatal(1,"Conflicting requests");
        @(negedge clk); mem_read=0; mem_write=0;
        rd(32'h1000,2,32'hfedc1234,0);
        @(negedge clk); addr=32'hfffffffc; mem_write=1; funct3=2; wdata=32'hdeadbeef;
        #1; tests=tests+1; if(high_fault !== 0) $fatal(1,"High memory store");
        @(negedge clk); mem_write=0; mem_read=1;
        #1; tests=tests+1; if(high_data !== 32'hdeadbeef || high_fault !== 0) $fatal(1,"High memory load");
        addr=0; #1; tests=tests+1; if(high_fault !== 1 || high_data !== 0) $fatal(1,"High memory wrap");
        mem_read=0; #1; tests=tests+1; if(fault !== 0 || rdata !== 0) $fatal(1,"Idle memory");
        @(negedge clk); addr=32'h11000; wdata=32'h76543210; funct3=2; mem_write=1;
        #1; tests=tests+1; if(large_fault !== 0) $fatal(1,"Large memory store");
        @(negedge clk); mem_write=0; mem_read=1;
        #1; tests=tests+1;
        if(large_data !== 32'h76543210 || large_fault !== 0) $fatal(1,"DMEM index above 14 bits");
        addr=32'h1000; #1; tests=tests+1;
        if(large_data !== 32'hfedc1234 || large_fault !== 0) $fatal(1,"DMEM large alias");
        addr=32'h11004; #1; tests=tests+1;
        if(large_data !== 0 || large_fault !== 1) $fatal(1,"DMEM large boundary");
        $display("PASS: tb_dmem (%0d checks)",tests); $finish;
    end
    initial begin #10000; $fatal(1,"DMEM timeout"); end
endmodule
