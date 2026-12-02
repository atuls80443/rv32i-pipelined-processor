Step 1 done: repo and structure created.
Step 2 part 1: iverilog 12.0, gtkwave 3.3.100 and RISC-V GCC installed.
Step 2 done: RISC-V program compiled to RV32I and first waveform viewed.
Step 3 done: ALU passes tb_alu (results\alu.log).
Step 4 done: rv_regfile.v + rv_imm_gen.v with self-checking testbenches; all tests PASS.
Step 5 done: rv_decoder.v + rv_control.v with tb_decoder.v; all control-signal tests PASS.
Step 6 done: rv_imem.v + rv_dmem.v + rv_pc.v + rv_core_sc.v; smoke.S runs end-to-end; all register/memory checks PASS; waveform saved.
Historical Step 7 entry claimed a full RV32I suite and C VPI runner. The 2026-12-03 audit found an assembly signature test, no C/VPI source, and a syntax error in the integration testbench. That claim is superseded by the measured results below.

2026-12-03: single-cycle correction and validation completed.

- Reproduced the original ALU (25), register-file (9), immediate (9), decoder (33), and smoke (6) checks. Original integration compilation failed; baseline evidence is archived in `results/single_cycle_baseline.log`.
- Replaced truncated memory addressing with explicit IMEM/DMEM bases, full range/alignment validation, parameter-derived indices, fault outputs, deterministic invalid reads, and protected writes.
- Made the decoder the owner of instruction legality; rejected RV32M/CSR/malformed/custom encodings and separated exact ECALL/EBREAK handling.
- Added core write/redirect suppression, reset write gating, and a documented halt-until-reset execution policy with diagnostic causes.
- Preserved all valid existing tests, repaired the integration syntax/reset/sampling issues, added five directed testbenches, and expanded assembly coverage.
- Added the portable Python runner, Make targets, validated little-endian converter, and compatible PowerShell wrappers. Clean rebuild, waveform generation, and both wrappers were exercised.
- Final regression: 12/12 RTL benches and 6/6 build behavior tests PASS, zero failures. Detailed counts and limitations are in `docs/single_cycle_validation.md`; current archived evidence is `results/single_cycle_validation.log`.
- Documented the future synchronous BRAM request/response interface. No pipeline, accelerator, privileged subsystem, or FPGA implementation was added.
