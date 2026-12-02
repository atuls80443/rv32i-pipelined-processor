$ErrorActionPreference = "Stop"

Write-Host "=== [1/3] Compiling Assembly ===" -ForegroundColor Cyan
riscv-none-elf-gcc -march=rv32i -mabi=ilp32 -nostdlib "-Wl,-Ttext=0x80000000" tests\asm\isa_test.S -o build\isa_test.elf

Write-Host "=== [2/3] Generating Hex ===" -ForegroundColor Cyan
.\tools\make_hex.ps1 build\isa_test.elf build\isa_test.hex

Write-Host "=== [3/3] Running Regression ===" -ForegroundColor Cyan
iverilog -g2012 -I rtl/common `
    -o build\tb_core_regression.vvp `
    rtl\single_cycle\rv_imem.v `
    rtl\single_cycle\rv_dmem.v `
    rtl\single_cycle\rv_pc.v `
    rtl\single_cycle\rv_regfile.v `
    rtl\single_cycle\rv_imm_gen.v `
    rtl\single_cycle\rv_decoder.v `
    rtl\single_cycle\rv_control.v `
    rtl\single_cycle\rv_alu.v `
    rtl\single_cycle\rv_core_sc.v `
    tb\integration\tb_core_regression.v

vvp build\tb_core_regression.vvp | Tee-Object -FilePath results\regression_pass.log