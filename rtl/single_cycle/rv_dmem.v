`default_nettype none
`include "rv_defs.vh"
module rv_dmem #(
    parameter MEM_WORDS = 16384,
    parameter [31:0] BASE_ADDR = `DMEM_BASE
) (
    input wire clk,
    input wire [31:0] addr,
    input wire [31:0] wdata,
    input wire [2:0] funct3,
    input wire mem_read,
    input wire mem_write,
    output reg [31:0] rdata,
    output wire fault
);
    localparam INDEX_BITS = (MEM_WORDS > 1) ? $clog2(MEM_WORDS) : 1;
    localparam [63:0] END_ADDR = {32'd0, BASE_ADDR} + 64'd4 * MEM_WORDS;
    reg [31:0] mem [0:MEM_WORDS-1];
    integer i;
    initial begin
        for (i = 0; i < MEM_WORDS; i = i + 1) mem[i] = 32'd0;
    end
    // synthesis translate_off
    initial begin
        if (MEM_WORDS < 1 || BASE_ADDR[1:0] != 0 || END_ADDR > 64'h100000000)
            $fatal(1, "Invalid DMEM geometry");
    end
    // synthesis translate_on
    wire [31:0] offset = addr - BASE_ADDR;
    wire [INDEX_BITS-1:0] word_idx = offset >> 2;
    wire [4:0] shift = {addr[1:0], 3'b000};
    wire in_range = (addr >= BASE_ADDR) && ({32'd0, addr} < END_ADDR);
    wire read_kind = (funct3 == 0 || funct3 == 1 || funct3 == 2 ||
                      funct3 == 4 || funct3 == 5);
    wire write_kind = (funct3 == 0 || funct3 == 1 || funct3 == 2);
    wire aligned = (funct3[1:0] == 0) ||
                   ((funct3[1:0] == 1) && !addr[0]) ||
                   ((funct3[1:0] == 2) && (addr[1:0] == 0));
    wire access_ok = in_range && aligned && !(mem_read && mem_write) &&
                     (!mem_read || read_kind) && (!mem_write || write_kind);
    assign fault = (mem_read || mem_write) && !access_ok;
    wire [31:0] read_word = (mem_read && access_ok) ? mem[word_idx] : 32'd0;
    wire [31:0] shifted = read_word >> shift;
    always @(*) begin
        rdata = 32'd0;
        if (mem_read && access_ok) begin
            case (funct3)
                3'b000: rdata = {{24{shifted[7]}}, shifted[7:0]};
                3'b001: rdata = {{16{shifted[15]}}, shifted[15:0]};
                3'b010: rdata = read_word;
                3'b100: rdata = {24'd0, shifted[7:0]};
                3'b101: rdata = {16'd0, shifted[15:0]};
                default: rdata = 32'd0;
            endcase
        end
    end
    always @(posedge clk) begin
        if (mem_write && access_ok) begin
            case (funct3)
                3'b000: mem[word_idx][8*addr[1:0] +: 8] <= wdata[7:0];
                3'b001: mem[word_idx][16*addr[1] +: 16] <= wdata[15:0];
                3'b010: mem[word_idx] <= wdata;
                default: ;
            endcase
        end
    end
endmodule
`default_nettype wire
