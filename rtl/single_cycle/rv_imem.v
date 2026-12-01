`default_nettype none
`include "rv_defs.vh"

module rv_imem #(
    parameter MEM_WORDS = 16384,        // 64 KB / 4
    parameter INIT_FILE = ""
) (
    input  wire [31:0] addr,
    output wire [31:0] instr
);

    reg [31:0] mem [0:MEM_WORDS-1];
    integer i;

    initial begin
        for (i = 0; i < MEM_WORDS; i = i + 1)
            mem[i] = 32'h00000013;      // NOP (addi x0,x0,0)
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, mem);
    end

    // Word-aligned, PC-relative indexing from RESET_PC
    wire [31:0] word_idx = (addr - `RESET_PC) >> 2;
    assign instr = mem[word_idx[13:0]];   // 14 bits = 16K words

endmodule
`default_nettype wire