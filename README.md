# Apin Server

Apin Server is an independent x86_64 operating-system project built around the upstream Linux kernel. It is not an Ubuntu or Debian derivative.

## Current status

The project has a reproducible Linux kernel and BusyBox initramfs boot in QEMU. The early userspace starts with a green serial-console CLI.

### Implemented

- Linux 6.18.71 kernel build for x86_64.
- Static BusyBox userspace in a compressed initramfs.
- Custom /init startup and Apin Server identity.
- Green default terminal foreground and shell prompt.
- Basic boot-time service startup through /etc/rcS.
- A service command supporting start, stop, restart, and status.
- A small heartbeat service used to verify service lifecycle in QEMU.

The current service manager is an early userspace implementation. It is not yet a production-grade supervisor and does not provide dependency ordering, crash restart policies, or persistent service logs.

## Build requirements

A Linux build host with make, GCC, binutils, bc, bison, flex, libelf-dev, libssl-dev, cpio, gzip, wget, and QEMU (qemu-system-x86) is required.

Run make help to see the available build and test targets.

This is an early development project, not a production-ready server distribution.
