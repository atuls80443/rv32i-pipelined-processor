Step 1 done: repo and structure created.
Step 2 part 1: iverilog 12.0, gtkwave 3.3.100 and RISC-V GCC installed.
Step 2 done: RISC-V program compiled to RV32I and first waveform viewed.
Step 3 done: ALU passes tb_alu (results\alu.log).
Step 4 done: rv_regfile.v + rv_imm_gen.v with self-checking testbenches; all tests PASS.
Step 5 done: rv_decoder.v + rv_control.v with tb_decoder.v; all control-signal tests PASS.
Step 6 done: rv_imem.v + rv_dmem.v + rv_pc.v + rv_core_sc.v; smoke.S runs end-to-end; all register/memory checks PASS; waveform saved.
Step 7 done: built full RV32I directed test suite, C VPI test runner; all instructions PASS.