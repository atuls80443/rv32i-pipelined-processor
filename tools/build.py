#!/usr/bin/env python3
"""Portable RV32I assembly/simulation runner. All generated files live in build/."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys

from bin_to_hex import convert

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
RTL = sorted((ROOT / "rtl/single_cycle").glob("*.v"))


def run(command, log, timeout=120):
    """Never use a shell; preserve child failures and bound every external tool."""
    command = [str(arg) for arg in command]
    print("+ " + subprocess.list2cmdline(command), flush=True)
    log.parent.mkdir(parents=True, exist_ok=True)
    try:
        result = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=timeout,
                                encoding="utf-8", errors="replace")
    except subprocess.TimeoutExpired as exc:
        partial = exc.stdout or b""
        if isinstance(partial, bytes):
            partial = partial.decode("utf-8", errors="replace")
        log.write_text(partial + "\nTIMEOUT\n", encoding="utf-8")
        raise RuntimeError(f"Timeout: {command[0]} (see {log})") from exc
    log.write_text(result.stdout, encoding="utf-8", newline="\n")
    print(result.stdout, end="", flush=True)
    if result.returncode:
        raise RuntimeError(f"Exit {result.returncode}: {command[0]} (see {log})")
    return result.stdout


def find_prefix(explicit):
    if explicit:
        return explicit
    for prefix in ("riscv-none-elf-", "riscv64-unknown-elf-", "riscv32-unknown-elf-"):
        if shutil.which(prefix + "gcc"):
            return prefix
    raise RuntimeError("RISC-V GCC missing; install a bare-metal toolchain and set RISCV_PREFIX or --prefix")


def check_tools(prefix):
    names = ["iverilog", "vvp"] + [prefix + tool for tool in ("gcc", "objcopy", "nm")]
    for name in names:
        if not shutil.which(name):
            raise RuntimeError(f"Required tool missing: {name}")
    versions = [f"Python {sys.version.split()[0]} ({sys.executable})"]
    for i, name in enumerate(names):
        flag = "-V" if name in ("iverilog", "vvp") else "--version"
        output = run([name, flag], BUILD / "logs" / f"tool_{i}.log")
        versions.append(f"{name}: {output.splitlines()[0]}")
    (BUILD / "tools.txt").write_text("\n".join(versions) + "\n", encoding="utf-8")
    print("PASS: required tools available; GNU make is optional")


def assembly(prefix, name):
    elf = BUILD / f"{name}.elf"
    binary = BUILD / f"{name}.bin"
    image = BUILD / ("smoke_word.hex" if name == "smoke" else f"{name}.hex")
    run([prefix + "gcc", "-march=rv32i", "-mabi=ilp32", "-mno-relax", "-nostdlib",
         "-Wl,--no-relax,--build-id=none,-Ttext=0x80000000,-e,_start",
         ROOT / f"tests/asm/{name}.S", "-o", elf], BUILD / "logs" / f"{name}_gcc.log")
    run([prefix + "objcopy", "-O", "binary", "-j", ".text", elf, binary],
        BUILD / "logs" / f"{name}_objcopy.log")
    count = convert(binary, image, words=256)
    print(f"{image.name}: {count} program words, padded to 256 words")
    if name == "isa_test":
        symbols = run([prefix + "nm", "-n", elf], BUILD / "logs" / "isa_symbols.log")
        entries = {parts[2]: int(parts[0], 16) for line in symbols.splitlines()
                   if len(parts := line.split()) == 3}
        wanted = ("jal_link", "jalr_link", "auipc_site")
        (BUILD / "isa_symbols.vh").write_text("".join(
            f"`define ISA_{key.upper()} 32'h{entries[key]:08x}\n" for key in wanted), encoding="ascii")


def simulation(bench):
    name = bench.stem
    executable = BUILD / f"{name}.vvp"
    run(["iverilog", "-g2012", "-I", "rtl/common", "-I", "build", "-s", name,
         "-o", executable, *RTL, bench], BUILD / "logs" / f"{name}_compile.log")
    output = run(["vvp", executable], BUILD / "logs" / f"{name}.log", timeout=30)
    if "PASS" not in output or "FAIL" in output or "ERROR:" in output or "WARNING:" in output:
        raise RuntimeError(f"Missing success or unexpected simulator diagnostic: {name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("check-tools", "smoke", "test", "clean", "wave", "hex"))
    parser.add_argument("--prefix", default=os.environ.get("RISCV_PREFIX"))
    parser.add_argument("--elf", type=Path)
    parser.add_argument("--hex", type=Path)
    parser.add_argument("--words", type=int)
    args = parser.parse_args()
    if args.action == "clean":
        # Refuse links/junctions and verify the exact workspace child before deletion.
        if BUILD.is_symlink() or (hasattr(BUILD, "is_junction") and BUILD.is_junction()):
            raise RuntimeError("Refusing to clean a linked build directory")
        if BUILD.resolve() != ROOT / "build":
            raise RuntimeError("Unsafe build path")
        if BUILD.exists():
            shutil.rmtree(BUILD)
        print("Removed generated build/ directory")
        return
    BUILD.mkdir(exist_ok=True)
    prefix = find_prefix(args.prefix)
    if args.action == "check-tools":
        check_tools(prefix)
    elif args.action == "hex":
        if not args.elf or not args.hex:
            parser.error("hex requires --elf and --hex")
        binary = args.hex.with_suffix(".bin")
        binary.parent.mkdir(parents=True, exist_ok=True)
        run([prefix + "objcopy", "-O", "binary", args.elf.resolve(), binary.resolve()],
            BUILD / "logs" / "make_hex.log")
        print(f"Wrote {convert(binary, args.hex, args.words)} words to {args.hex}")
    elif args.action in ("smoke", "wave"):
        assembly(prefix, "smoke")
        simulation(ROOT / "tb/unit/tb_core_sc.v")
        if args.action == "wave":
            print(f'Waveform: {BUILD / "core_sc.vcd"}\nView with: gtkwave build/core_sc.vcd')
    elif args.action == "test":
        summary = BUILD / "logs" / "summary.txt"
        summary.parent.mkdir(parents=True, exist_ok=True)
        summary.write_text("INCOMPLETE: regression in progress\n", encoding="ascii")
        run([sys.executable, ROOT / "tools/test_build.py"], BUILD / "logs" / "test_build.log")
        assembly(prefix, "smoke")
        assembly(prefix, "isa_test")
        benches = sorted((ROOT / "tb").rglob("tb_*.v"))
        passed = []
        for bench in benches:
            simulation(bench)
            passed.append(bench.stem)
        text = f"PASS: {len(passed)}/{len(benches)} RTL benches; 0 failures\n" + "\n".join(passed) + "\n"
        summary.write_text(text, encoding="ascii")
        print(text)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        sys.exit(1)
