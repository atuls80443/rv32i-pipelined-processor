# RV32I processor: verified single-cycle reference

The current milestone is a modular, 32-bit single-cycle processor in Verilog. A five-stage pipeline and custom accelerator are future work. This reference implements RV32I integer computation and aligned memory operations with a deliberately limited bare-metal execution environment; it is **not a claim of full architectural compliance**.

## Architecture

Nine modules in `rtl/single_cycle/` implement the PC, instruction memory, decoder, control, immediate generator, register file, ALU, data memory, and core integration. Instructions and data are held in separate memories. Reads are asynchronous; PC/register updates and stores occur on the rising clock edge. `x0` always reads zero. Reset is active high and synchronous for architectural state; write enables are suppressed whenever reset is asserted.

`rv_decoder` owns encoding legality. `rv_control` consumes its `illegal` output and emits safe controls. The core suppresses writeback and redirects for a faulting instruction, and the data memory independently rejects invalid writes. Faults, ECALL, and EBREAK stop execution until reset; no privileged trap handler is implemented.

## Instruction support

| Category | Instructions / behavior |
| --- | --- |
| Register arithmetic/logic | ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND |
| Immediate arithmetic/logic | ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI |
| Upper immediate | LUI, AUIPC |
| Control flow | JAL, JALR, BEQ, BNE, BLT, BGE, BLTU, BGEU |
| Loads | LB, LH, LW, LBU, LHU |
| Stores | SB, SH, SW, with little-endian byte masking |
| Ordering | Base FENCE is a no-op: this core has no outstanding transactions or external observers |
| Environment | Exact ECALL and EBREAK encodings produce distinct halt reasons |
| Rejected | RV32M, CSR operations, FENCE.I, privileged operations, compressed encodings, malformed/reserved encodings, custom-0 |

FENCE with `funct3=000` ignores reserved `fm`, `rs1`, and `rd` fields; this is intentional forward-compatible base FENCE handling. The custom opcode macro remains reserved, but `custom_en` and its writeback are disabled.

## Memory map

| Region | Default inclusive range | Default capacity |
| --- | --- | --- |
| IMEM | `0x80000000`–`0x8000ffff` | 16,384 words / 64 KiB |
| DMEM | `0x80010000`–`0x8001ffff` | 16,384 words / 64 KiB |
| Reset PC | `0x80000000` | Fixed |
| Smoke data | `0x80010000` | First data word |
| Integration signature | `0x80010400` | DMEM word 256 onward |

Core parameters are `IMEM_WORDS`, `DMEM_WORDS`, `IMEM_INIT`, `IMEM_BASE_ADDR`, and `DMEM_BASE_ADDR`. Memories expose `MEM_WORDS` and `BASE_ADDR`; IMEM also exposes `INIT_FILE`. Bases must be word aligned, depths positive, and regions must not wrap beyond the 32-bit address space. The configured IMEM must contain the fixed reset address. The assembler/link address and software data addresses must match any changed map.

The default regions are disjoint. These are Harvard memories, not a unified bus: loads cannot access IMEM, stores cannot change instructions, and peripherals are not present. Full-address range checking precedes parameter-sized indexing, including for non-power-of-two depths. Instruction fetches and word accesses require four-byte alignment; halfwords require two-byte alignment. Invalid reads/fetches return zero with `fault=1`, and invalid stores leave RAM unchanged. IMEM initializes to NOPs before optional image loading; DMEM initializes to zero and retains its contents across core reset.

Testbenches deliberately use smaller memories (including 67/323-word data memories); the memory unit tests also cover depths 1, 3, and 16,385.

## Tools and commands

Required: Python 3.10+, Icarus Verilog (`iverilog` and `vvp`), and bare-metal RISC-V GCC/binutils (`gcc`, `objcopy`, `nm`). GNU make and GTKWave are optional. Validated on Windows with Python 3.13.9, Icarus 12.0 devel, xPack RISC-V GCC 15.2.0, and binutils 2.45. GNU make was not available in the validation environment, so the equivalent Python entry points were executed.

From the repository root:

```text
python tools/build.py check-tools
python tools/build.py smoke
python tools/build.py test
python tools/build.py wave
python tools/build.py clean
```

With GNU make installed, equivalent targets are `make check-tools`, `make smoke`, `make test`, `make wave`, and `make clean`. Set `PYTHON=python3` if needed. `wave` runs smoke and creates `build/core_sc.vcd`; open it separately with `gtkwave build/core_sc.vcd`.

The runner auto-detects `riscv-none-elf-`, `riscv64-unknown-elf-`, or `riscv32-unknown-elf-`. Override explicitly, including an absolute toolchain prefix if needed:

```text
python tools/build.py test --prefix riscv64-unknown-elf-
make test RISCV_PREFIX=riscv64-unknown-elf-
```

The `RISCV_PREFIX` environment variable is also supported. The existing PowerShell entry point remains available: `./run_regression.ps1`. `tools/make_hex.ps1 ELF HEX` delegates to the same validated converter.

Assembly uses `-march=rv32i -mabi=ilp32 -mno-relax -nostdlib`, links `.text` at `0x80000000`, and disables linker relaxation. The runner creates ELF, binary, and word-oriented hex files. Conversion explicitly reads little-endian words and zero-pads a partial final word. Test images are padded with NOPs to 256 words; oversized images fail. This build is for the supplied assembly-only tests, not a C runtime or general data-section loader.

Every regression compiles and runs all `tb_*.v` benches, checks child exit codes, and requires a PASS result. Failures and simulation timeouts return nonzero. Output and logs go to `build/`, which is created automatically. `build/logs/summary.txt` only reports PASS after the complete suite succeeds. `clean` removes generated `build/` contents, preserving source and archived evidence.

## Repository structure

```text
rtl/common/             Opcode, ALU, immediate, and memory-map definitions
rtl/single_cycle/       Nine reference-core modules
rtl/pipeline/, rtl/top/ Future milestone placeholders
tb/unit/               Unit, encoding-legality, smoke, and fault tests
tb/integration/        Assembly signature regression
tests/asm/             smoke.S and expanded isa_test.S
tools/                 Portable runner, converter, and build behavior tests
docs/                  Progress, validation record, and future memory proposal
results/               Archived baseline and current validation evidence
build/                 Ignored ELF/bin/hex/VVP/VCD files and current logs
sw/, tb/common/        Reserved project structure
```

## Validation and limitations

On 2026-12-03, **12/12 RTL benches and 6/6 build behavior tests passed**, with zero final failures. See [the validation record](docs/single_cycle_validation.md) for per-suite counts, baseline failures, actual commands, changed files, and test coverage. Existing historical logs are preserved; they are not substitutes for fresh regression results.

`halt_cause_dbg` is 0 for running/reset, 1 for illegal instruction, 2 for fetch fault, 3 for data fault, 4 for misaligned taken control-flow target, 5 for ECALL, and 6 for EBREAK. `fault_dbg` covers reasons 1–4; `ecall_dbg` and `ebreak_dbg` distinguish environment stops. The cause and PC persist until reset. Debug outputs show the current combinational stop condition before its latching edge, so testbenches must sample settled signals. An aligned jump into unmapped memory can retire its link before the following fetch faults; a misaligned jump suppresses its own link write.

There are no CSRs, exception vectors, privilege modes, interrupts, misaligned-access emulation, caches, peripherals, RV32M, or accelerator. Unknown/X-valued simulation inputs are outside the defined execution environment. Reset must be clocked before execution. No formal proof, architectural compliance suite, differential ISA run, FPGA synthesis/resource report, or timing closure is claimed.

Asynchronous memories preserve the current single-cycle timing. A proposed synchronous BRAM interface and its pipeline implications are documented in the [validation record](docs/single_cycle_validation.md). The recommended next milestone is retirement-trace differential verification of this reference, followed by a separately validated five-stage implementation.
