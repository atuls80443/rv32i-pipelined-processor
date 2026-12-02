PYTHON ?= python
# Auto-detection supports riscv-none-elf-, riscv64-unknown-elf-, riscv32-unknown-elf-.
ifneq ($(strip $(RISCV_PREFIX)),)
PREFIX_ARG = --prefix "$(RISCV_PREFIX)"
endif

.PHONY: check-tools smoke test clean wave
check-tools smoke test clean wave:
	$(PYTHON) tools/build.py $@ $(PREFIX_ARG)
