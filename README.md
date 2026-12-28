# Apin Server

Apin Server is an independent x86_64 operating-system project built around the upstream Linux kernel. It is not an Ubuntu or Debian derivative.

## Current status

The project has a reproducible Linux kernel and BusyBox initramfs boot in QEMU. The early userspace starts with a green serial-console CLI.

### Implemented

- Linux 6.18.71 kernel build for x86_64.
- Static BusyBox userspace in a compressed initramfs.
- Custom /init startup and Apin Server identity.
- Green default terminal foreground and shell prompt.
- Boot-time service startup and basic service lifecycle commands.
- Ethernet interface activation and DHCP IPv4 configuration.
- DHCP-provided default gateway and DNS resolver configuration.
- Network commands: netctl status, netctl dhcp, and netctl down.
- QEMU integration test for DHCP acquisition and interface shutdown.

The network manager currently targets wired Ethernet interfaces and DHCP. Static addressing, Wi-Fi, VLANs, and persistent network profiles are not implemented yet.

## Build requirements

A Linux build host with make, GCC, binutils, bc, bison, flex, libelf-dev, libssl-dev, cpio, gzip, wget, and QEMU (qemu-system-x86) is required.

Run make help to see the available build and test targets.

This is an early development project, not a production-ready server distribution.
