`default_nettype none
`include "rv_defs.vh"

module rv_dmem #(
    parameter MEM_WORDS = 16384         // 64 KB / 4
) (
    input  wire clk,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [2:0]  funct3,
    input  wire mem_read,
    input  wire mem_write,
    output reg [31:0] rdata
);

    reg [31:0] mem [0:MEM_WORDS-1];
    integer i;

    initial begin
        for (i = 0; i < MEM_WORDS; i = i + 1)
            mem[i] = 32'd0;
    end

    wire [31:0] word_idx = (addr - `RESET_PC) >> 2;
    wire [1:0] byte_off = addr[1:0];

    // Read combinational
    always @(*) begin
        rdata = 32'd0;
        if (mem_read) begin
            case (funct3)
                3'b000: begin // LB  signed byte
                    case (byte_off)
                        2'd0: rdata = {{24{mem[word_idx[13:0]][7]}}, mem[word_idx[13:0]][7:0]};
                        2'd1: rdata = {{24{mem[word_idx[13:0]][15]}}, mem[word_idx[13:0]][15:8]};
                        2'd2: rdata = {{24{mem[word_idx[13:0]][23]}}, mem[word_idx[13:0]][23:16]};
                        2'd3: rdata = {{24{mem[word_idx[13:0]][31]}}, mem[word_idx[13:0]][31:24]};
                    endcase
                end
                3'b001: begin // LH  signed half
                    rdata = byte_off[1] ? {{16{mem[word_idx[13:0]][31]}}, mem[word_idx[13:0]][31:16]}
                                        : {{16{mem[word_idx[13:0]][15]}}, mem[word_idx[13:0]][15:0]};
                end
                3'b010: rdata = mem[word_idx[13:0]];    // LW
                3'b100: begin // LBU unsigned byte
                    case (byte_off)
                        2'd0: rdata = {24'd0, mem[word_idx[13:0]][7:0]};
                        2'd1: rdata = {24'd0, mem[word_idx[13:0]][15:8]};
                        2'd2: rdata = {24'd0, mem[word_idx[13:0]][23:16]};
                        2'd3: rdata = {24'd0, mem[word_idx[13:0]][31:24]};
                    endcase
                end
                3'b101: begin // LHU unsigned half
                    rdata = byte_off[1] ? {16'd0, mem[word_idx[13:0]][31:16]}
                                        : {16'd0, mem[word_idx[13:0]][15:0]};
                end
                default: rdata = mem[word_idx[13:0]];
            endcase
        end
    end

    // Write (synchronous) 
    always @(posedge clk) begin
        if (mem_write) begin
            case (funct3)
                3'b000: begin // SB
                    case (byte_off)
                        2'd0: mem[word_idx[13:0]][7:0] <= wdata[7:0];
                        2'd1: mem[word_idx[13:0]][15:8] <= wdata[7:0];
                        2'd2: mem[word_idx[13:0]][23:16] <= wdata[7:0];
                        2'd3: mem[word_idx[13:0]][31:24] <= wdata[7:0];
                    endcase
                end
                3'b001: begin // SH
                    if (byte_off[1]) mem[word_idx[13:0]][31:16] <= wdata[15:0];
                    else             mem[word_idx[13:0]][15:0]  <= wdata[15:0];
                end
                3'b010: mem[word_idx[13:0]] <= wdata;   // SW
                default: ;
            endcase
        end
    end

endmodule
`default_nettype wire