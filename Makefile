SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help check-deps build test clean

help:
	@printf '%s\n' 'Apin Server development targets:' '  make check-deps  Check required host tools' '  make build       Build Linux kernel and BusyBox initramfs' '  make test        Boot the image in QEMU and verify startup' '  make clean       Remove generated build files'

check-deps:
	@for tool in wget tar make gcc bc bison flex perl python3 cpio gzip xz qemu-system-x86_64 truncate mkfs.ext4; do \
		command -v "$$tool" >/dev/null 2>&1 || { echo "Missing required tool: $$tool"; exit 1; }; \
	done
	@echo "Host dependencies: OK"

build: check-deps
	./scripts/build.sh

test: build
	./scripts/test-qemu.sh

clean:
	rm -rf build
