`timescale 1ns/1ps
`include "rv_defs.vh"
module tb_decode_legality;
    reg [31:0] instr = 0;
    wire [6:0] opcode, funct7;
    wire [2:0] funct3;
    wire illegal, legal, rw, mr, mw, branch, jal, jalr, custom_en;
    integer tests=0, f, g, sh;
    rv_decoder dec(.instr(instr), .opcode(opcode), .rd(), .funct3(funct3),
        .rs1(), .rs2(), .funct7(funct7), .alu_ctrl(), .illegal(illegal));
    rv_control ctl(.opcode(opcode), .illegal(illegal), .reg_write(rw),
        .mem_read(mr), .mem_write(mw), .wb_sel(), .alu_src_a(), .alu_src_b(),
        .imm_sel(), .branch(branch), .jal(jal), .jalr(jalr), .custom_en(custom_en), .legal(legal));
    task check(input [31:0] word, input valid);
        begin
            instr=word; #1; tests=tests+1;
            if (illegal !== !valid || legal !== valid) $fatal(1,"Legality word=%h expected=%b",word,valid);
            if (!valid && {rw,mr,mw,branch,jal,jalr,custom_en} !== 0)
                $fatal(1,"Illegal control side effects %h",word);
            if (custom_en !== 0) $fatal(1,"Custom enabled");
        end
    endtask
    initial begin
        // Exhaust all funct7/funct3 combinations, independent ISA whitelist.
        for(g=0;g<128;g=g+1) for(f=0;f<8;f=f+1)
            check((g<<25)|(2<<20)|(1<<15)|(f<<12)|(3<<7)|7'h33,
                  g==0 || (g==32 && (f==0 || f==5)));
        for(g=0;g<128;g=g+1) for(sh=0;sh<32;sh=sh+31) begin
            check((g<<25)|(sh<<20)|(1<<15)|(1<<12)|(3<<7)|7'h13,g==0);
            check((g<<25)|(sh<<20)|(1<<15)|(5<<12)|(3<<7)|7'h13,g==0 || g==32);
        end
        for(f=0;f<8;f=f+1) begin
            check((f<<12)|7'h67,f==0);
            check((f<<12)|7'h63,f==0 || f==1 || f>=4);
            check((f<<12)|7'h03,f==0 || f==1 || f==2 || f==4 || f==5);
            check((f<<12)|7'h23,f<=2);
            check((f<<12)|7'h0f,f==0);
            check((f<<12)|7'h73,f==0);
        end
        check(32'h00000073,1); check(32'h00100073,1);
        check(32'h00200073,0); check(32'h30200073,0); check(32'h10500073,0);
        check(32'h00008073,0); check(32'h000000f3,0);
        check(32'hffffffff,0); check(0,0); check(32'h0020818b,0);
        check(32'hfff0f18f,0); // Unsupported FENCE funct3.
        check(32'hfff0808f,1); // FENCE ignores reserved fm, rs1 and rd fields.
        check(32'h8330000f,1); // Stronger base FENCE suffices for FENCE.TSO encoding.
        check(32'h800000b7,1); check(32'h80000097,1); check(32'h002000ef,1);
        $display("PASS: tb_decode_legality (%0d checks)",tests); $finish;
    end
    initial begin #10000; $fatal(1,"Decode timeout"); end
endmodule
