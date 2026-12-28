# Apin Server

Apin Server is an independent x86_64 operating-system project built around the upstream Linux kernel. It is not an Ubuntu or Debian derivative.

## Current status

The project is at its initial bring-up stage. The first milestone is a reproducible Linux kernel and BusyBox initramfs boot in QEMU, with a verified serial-console startup marker.

## Build requirements

A Linux build host with `make`, GCC, binutils, `bc`, `bison`, `flex`, `libelf-dev`, `libssl-dev`, `cpio`, `gzip`, `wget`, and QEMU (`qemu-system-x86`) is required.

Run `make help` to see the available build and test targets.

This is an early development project, not a production-ready server distribution.