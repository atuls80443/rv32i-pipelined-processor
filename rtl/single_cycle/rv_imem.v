`default_nettype none
`include "rv_defs.vh"
module rv_imem #(
    parameter MEM_WORDS = 16384,
    parameter INIT_FILE = "",
    parameter [31:0] BASE_ADDR = `IMEM_BASE
) (
    input wire [31:0] addr,
    output wire [31:0] instr,
    output wire fault
);
    localparam INDEX_BITS = (MEM_WORDS > 1) ? $clog2(MEM_WORDS) : 1;
    localparam [63:0] END_ADDR = {32'd0, BASE_ADDR} + 64'd4 * MEM_WORDS;
    reg [31:0] mem [0:MEM_WORDS-1];
    integer i;
    initial begin
        for (i = 0; i < MEM_WORDS; i = i + 1) mem[i] = 32'h00000013;
        if (INIT_FILE != "") $readmemh(INIT_FILE, mem);
    end
    // synthesis translate_off
    initial begin
        if (MEM_WORDS < 1 || BASE_ADDR[1:0] != 0 || END_ADDR > 64'h100000000)
            $fatal(1, "Invalid IMEM geometry");
    end
    // synthesis translate_on
    wire [31:0] offset = addr - BASE_ADDR;
    wire [INDEX_BITS-1:0] word_idx = offset >> 2;
    wire valid_addr = (addr >= BASE_ADDR) && ({32'd0, addr} < END_ADDR)
                     && (addr[1:0] == 2'b00);
    assign fault = !valid_addr;
    // Validate the full address before using the parameter-sized index.
    assign instr = valid_addr ? mem[word_idx] : 32'd0;
endmodule
`default_nettype wire
