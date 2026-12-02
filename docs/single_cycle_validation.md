# Single-cycle validation record

Validation date: 2026-12-03. Scope: the existing nine-module single-cycle processor and its verification infrastructure. All changes remain uncommitted; no remote publication was performed.

## Audit and baseline reproduction

The audit covered every RTL module and testbench, both assembly programs, build/conversion scripts, README, progress log, ignore rules, and archived result logs. `rtl/pipeline`, `rtl/top`, `sw`, and several other directories contain placeholders. No applicable `AGENTS.md` was found. No C/VPI runner source exists in this checkout despite the old progress entry.

The working tree was clean at the start. Before behavioral edits, all RTL was compiled with `iverilog -g2012 -I rtl/common`, selecting each testbench with `-s`, and simulations ran with `vvp`. Original assembly was compiled using the existing `riscv-none-elf-gcc`/PowerShell flow.

| Original test | Observed baseline |
| --- | --- |
| ALU | PASS, 25 checks |
| Register file | PASS, 9 checks |
| Immediate generator | PASS, 9 checks |
| Decoder/control | PASS, 33 checks |
| Single-cycle smoke | PASS, 6 checks; short-image `$readmemh` warning |
| Hello | Ran and printed count=4; originally had no assertion |
| Assembly integration | Compile failed at `tb_core_regression.v:92`: missing closing `end`; no executable simulation |

The baseline integration script still attempted `vvp` after the compiler failure. Thus the tracked historical integration PASS log did not establish that the checked-out source worked. The smoke test passed partly because address zero silently aliased the original data-memory base. Evidence is preserved in `results/single_cycle_baseline.log`; historical files were not overwritten.

Tools found: Icarus/vvp 12.0 devel (`s20150603-1539-g2693dd32b`), Python 3.13.9, xPack `riscv-none-elf-gcc` 15.2.0, binutils 2.45, and GTKWave. GNU make was absent from PATH. The normal Windows execution sandbox failed initialization; approved commands outside that sandbox performed the local builds. No compiler installation was needed.

## Confirmed bugs and corrections

| Finding | Correction and evidence |
| --- | --- |
| Both memories indexed `(addr - RESET_PC) >> 2` through `[13:0]` | Independent configurable bases, full-address range checks, `$clog2` indices, and a one-bit minimum index for depth 1. Tests cover depths 1, 3, and 16,385, including the previously inaccessible 16,384th index. |
| Out-of-range and unaligned accesses silently aliased/truncated | Reject invalid accesses, return zero on invalid reads/fetches, report fault, and block writes. Test below-base, first invalid address, old +64 KiB alias, address zero, top-of-space, and wraparound cases. |
| R-type decode used only funct7 bit 5 | Validate all funct7/funct3 combinations. The sweep rejects all RV32M patterns and reserved combinations. |
| Shift immediates, JALR, branches, and memory operation widths were not validated | Validate each supported encoding in `rv_decoder`; the control unit consumes `illegal` instead of duplicating field validation. |
| All SYSTEM opcodes looked like ECALL and were accepted | Recognize only exact `00000073` and `00100073`; CSR, MRET/WFI, and malformed forms stop as illegal. ECALL and EBREAK have distinct diagnostics. |
| Custom-0 enabled register writeback without an accelerator | Retain its reserved opcode macro, mark it illegal, and keep `custom_en=0`. |
| Decoder illegal status did not suppress core architectural effects | Qualify register commit, memory requests, and redirects. Snapshot tests compare every register and every data word after illegal/faulting instructions. |
| A decoded store could write while reset was asserted | Gate both memory requests and register writes with reset; separately test reset during SW and ADDI. RAM is retained across reset. |
| Taken targets with bit 1 set were fetched as another word | Check target alignment at the source branch/jump, suppress link write, and hold the source PC. A not-taken misaligned branch does not stop. |
| Core testbenches released reset/sampled state at rising edges | Drive reset on falling edges, inspect architectural state after NBA settling, and sample combinational halt diagnostics after settling. |
| Test failures/timeouts could exit successfully | Use `$fatal(1, ...)`; the runner checks process status and bounds simulator execution. The initial new integration sampling failure returned exit 1 as expected. |
| Regression syntax error and fixed-cycle completion | Restore the missing `end`, require a settled ECALL stop, add a timeout and positive completion signature, retain all prior valid signature assertions. |
| Existing conversion assumed a multiple-of-four binary size | Explicit little-endian packing, zero padding for a partial word, empty/oversized-image rejection, tested NOP padding. |
| Scripts assumed `build/` existed and ignored native failures | Portable Python creates directories, invokes tools without a shell, propagates failures, and supplies thin Make/PowerShell entry points. |

The ALU, register file, immediate generator, and PC implementation did not require behavioral rewrites. Existing x0 handling and register-file reset priority were correct. The original LH/LHU signature expectations were correct; their assembly comments were wrong and were corrected. Existing JAL/JALR return-address values were also correct, but now come from ELF labels to avoid stale hardcoded PCs.

## Architectural decisions

The default IMEM occupies `0x80000000..0x8000ffff`; DMEM occupies `0x80010000..0x8001ffff`. Reset remains `0x80000000`. Distinct bases remove accidental alias dependence and make software intent explicit. The core passes configurable bases to the two memories; software/linker configuration must be kept consistent. Parameterized memories require positive depth, aligned bases, and no address-space wrap. Simulation guards diagnose invalid geometry; guards are excluded from synthesis. The extended end-address arithmetic permits a valid final word at `0xfffffffc` without arithmetic wrap.

Each legal memory operation is naturally aligned within one word. Because both region endpoints are word aligned, validating the starting address plus natural alignment is sufficient to keep the complete byte/halfword/word access inside the region. Read and write asserted together are treated as an invalid memory request. Byte/halfword stores modify only selected lanes. No memory-wide synchronous reset was added.

The execution policy is **halt until reset**, preserving the stopped PC, rather than silently skipping an illegal instruction or inventing privileged trap state. This is a project execution-environment choice, not an implementation of RISC-V machine-mode exceptions.

| `halt_cause_dbg` | Meaning | Architectural effect |
| --- | --- | --- |
| 0 | Running/reset | Ordinary execution, or synchronous reset |
| 1 | Illegal/unsupported instruction | Hold PC, no register or memory write |
| 2 | Instruction fetch range/alignment fault | Zero fetch word, hold PC, no writes |
| 3 | Data range/alignment/width fault | No store and no load writeback; hold PC |
| 4 | Misaligned taken branch/JAL/JALR target | Hold source PC and suppress link write |
| 5 | Exact ECALL | Stop; no syscall service or privileged trap |
| 6 | Exact EBREAK | Stop; no external debug protocol |

Fetch faults take diagnostic priority over decoding the returned zero word as illegal. Fault outputs cover reasons 1–4. The halt reason is latched at the next rising edge and retained until reset. Before that edge, diagnostics expose the combinational condition, so monitors must allow settling. Reset masks diagnostics immediately and resets PC/registers/halt state on the clock edge. DMEM contents survive reset.

Memory requests are qualified by reset, halt state, fetch validity, and decoder legality. They deliberately do not depend on the memory's own fault output: doing so would create a combinational feedback loop. The memory checks requests and blocks bad writes internally; the resulting fault blocks load writeback. Other instruction classes cannot assert a store concurrently with their fault.

JALR clears target bit zero before checking four-byte alignment. Only taken branches check target alignment. An aligned jump to unmapped memory may commit its link before the next fetch reports a range fault. These alignment/link rules follow the [RV32I specification](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html); the halt response is this project's limited environment policy.

Base FENCE has no additional work in this isolated, single-hart core with no outstanding accesses. `funct3=000` accepts and ignores reserved FENCE fields for forward compatibility, including conservatively treating the FENCE.TSO encoding as a full base fence. FENCE.I remains unsupported. ECALL and EBREAK are recognized without introducing CSRs or privilege state.

## Verification coverage and results

All previous valid checks remain. The integration assembly now exercises all implemented computation, load/store, and control-flow categories. It stores 48 checked signature words and reaches ECALL only after a positive completion marker. Every branch condition is exercised both taken and not taken. JAL/JALR links use generated ELF-symbol expectations; the JALR operand is deliberately odd. Additional coverage checks SLTIU, extreme immediate shifts, LUI/AUIPC, SB/SH preservation, the previously unchecked LW result, x0 writes, and FENCE progress.

| Final suite | Result | Checks/scenarios |
| --- | --- | ---: |
| `tb_alu` | PASS | 27 |
| `tb_regfile` | PASS | 9 |
| `tb_imm_gen` | PASS | 9 |
| `tb_decoder` | PASS | 33 |
| `tb_decode_legality` | PASS | 1,600 |
| `tb_imem` | PASS | 15 |
| `tb_dmem` | PASS | 62 |
| `tb_pc` | PASS | 7 |
| `tb_illegal` | PASS | 35 |
| `tb_core_sc` | PASS | 7 |
| `tb_hello` | PASS | 1 |
| `tb_core_regression` | PASS | 48 |
| Python build behavior tests | PASS | 6 |

Final outcome: **12/12 RTL benches, 1,853 reported directed checks/scenarios, and 6/6 Python tests; zero final failures.** A scenario may contain multiple assertions; these totals are not a coverage percentage or compliance metric. The encoding sweep exhausts R-type funct7/funct3 combinations and shift-immediate funct7 values at shift amounts 0/31; it does not exhaust all 32-bit instruction words.

An intermediate integration run failed because a `wait` reacted to a transient combinational halt indication. Sampling at a falling edge plus a settling delay corrected the bench without weakening expected signatures. All following complete runs passed, including the clean rebuild and PowerShell regression wrapper. Final RTL logs contain no simulator warning/error diagnostics.

The Python checks verify little-endian conversion, partial-word/NOP padding, empty/oversized rejection, nonzero child exit propagation, and external-process timeout behavior. GUI waveform viewing was not part of verification; waveform file generation was checked.

## Commands executed and reproduction

Baseline commands included:

```powershell
$rtl = (Get-ChildItem rtl/single_cycle -Filter *.v).FullName
# Run separately for alu, regfile, imm_gen, decoder, hello, core_sc:
iverilog -g2012 -I rtl/common -s tb_alu -o build/baseline/alu.vvp @rtl tb/unit/tb_alu.v
vvp build/baseline/alu.vvp
riscv-none-elf-gcc -march=rv32i -mabi=ilp32 -nostdlib '-Wl,-Ttext=0x80000000' tests/asm/smoke.S -o build/smoke.elf
./tools/make_hex.ps1 build/smoke.elf build/smoke_word.hex
./run_regression.ps1
```

After each RTL group, the relevant benches were compiled with `iverilog -g2012 -I rtl/common -s tb_NAME` and executed with `vvp`: first IMEM/DMEM, then decoder/legality/PC/illegal. Complete verification used:

```text
python tools/build.py check-tools
python tools/build.py test
python tools/build.py clean
python tools/build.py wave
./tools/make_hex.ps1 build/smoke.elf build/compat_smoke.hex
./run_regression.ps1
git diff --check
```

The clean operation was followed by a successful fresh build. The baseline was archived first. `wave` executes the smoke build/simulation path and creates its VCD. The compatibility conversion produced the expected nine-word smoke image. `run_regression.ps1` invokes the full Python regression and returns its exit code. GNU make targets are thin wrappers over these Python actions; GNU make itself could not be executed because it was not installed.

For a fresh local run, install the required tools on PATH and execute `python tools/build.py check-tools` followed by `python tools/build.py test`. Supply `--prefix PATH_TO_TOOLCHAIN/riscv-none-elf-` if auto-detection does not find GCC. No Python packages are required. Current compiler/simulator logs are under `build/logs/`; a final evidence snapshot is in `results/single_cycle_validation.log`.

## Files created and modified

Created: `Makefile`; `tools/build.py`, `tools/bin_to_hex.py`, `tools/test_build.py`; `tb/unit/tb_imem.v`, `tb_dmem.v`, `tb_pc.v`, `tb_illegal.v`, `tb_decode_legality.v`; this document; and the baseline/current evidence logs in `results/`.

Modified: `README.md`, `.gitignore`, `docs/progress_log.md`, `run_regression.ps1`, `tools/make_hex.ps1`, `rtl/common/rv_defs.vh`, `rtl/single_cycle/rv_imem.v`, `rv_dmem.v`, `rv_decoder.v`, `rv_control.v`, `rv_core_sc.v`, all six pre-existing unit benches, `tb/integration/tb_core_regression.v`, and both assembly programs. Generated outputs remain in ignored `build/`; the other four RTL modules and future implementation directories retain their original behavior.

## Future Artix-7 memory interface proposal

The current combinational read ports must remain asynchronous to preserve single-cycle execution. Artix-7 block RAM requires synchronous read behavior; asynchronous RAM descriptions instead suit distributed memory or logic. This distinction is documented by [AMD UG901](https://docs.amd.com/r/2025.2-English/ug901-vivado-synthesis/Choosing-Between-Distributed-RAM-and-Dedicated-Block-RAM). Adding a RAM_STYLE attribute alone cannot remove the timing mismatch.

For the future pipeline, introduce separate instruction/data request and response interfaces:

| Direction | Signals | Contract |
| --- | --- | --- |
| Core to memory | `req_valid`, `addr[31:0]` | Request accepted at a rising edge when ready |
| Data write request | `write`, `wdata[31:0]`, `wstrb[3:0]` | Byte lanes already selected; exactly one write per acceptance |
| Memory to core | `req_ready` | Can initially be tied high for fixed-latency local RAM |
| Memory to core | `rsp_valid`, `rdata[31:0]`, `rsp_fault` | Registered response one cycle after acceptance in the initial BRAM wrapper |

This is a proposed contract, not implemented RTL. Carry request metadata (PC, destination register, width/sign, byte offset, and a valid/epoch tag) alongside the response. Check address/width/alignment before writing; return errors with the corresponding transaction. Use explicit byte enables and choose/document read-during-write behavior. Avoid a memory-wide reset loop; reset response-valid/control state and configure initialization separately.

In IF, request an address in one cycle and associate the following response with the correct PC. Redirects must discard stale fetch responses. In MEM, retain load metadata until registered data is available, then perform extension and WB. This affects load-use stalls and forwarding availability. A memory hold must not replay a store; valid/ready acceptance must occur once. Multi-cycle peripherals will later need backpressure and outstanding-request rules. Decide precisely where BRAM output registers sit relative to IF/ID and MEM/WB before claiming a five-stage timing diagram.

Validate the proposed wrapper separately in Vivado with inferred-resource reports, RAM collision tests, timing constraints, and board-specific initialization. None of those FPGA checks was performed in this task.

## Remaining limits and next milestone

The reference has no privileged traps/CSRs, interrupts, operating-system ABI services, general C startup/linker script, unified memory, peripherals, compressed instructions, multiply/divide, caches, or custom accelerator. Misaligned data accesses stop rather than being emulated. Simulation initial RAM values are an FPGA-oriented initialization model, not portable ASIC power-on guarantees. Unknown/X inputs and invalid synthesis parameter configurations are outside the execution contract.

Directed simulation is substantial evidence for this milestone, but not formal proof or a full RV32I compliance claim. No architectural test framework, reference-ISS comparison, formal run, Vivado synthesis, place/route, or FPGA test was executed. The next recommended milestone is a retirement trace plus differential/randomized verification of this reference; then develop the five-stage pipeline in its own modules and compare architectural retirement streams while adding stalls, forwarding, flushes, and the documented synchronous-memory timing.
