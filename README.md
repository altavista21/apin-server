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
- Storage inventory for block devices and partitions through sysfs.
- Filesystem and mounted-volume inspection.
- Explicit filesystem mounting and unmounting with storctl.
- Read-only mount mode using storctl mount DEVICE MOUNTPOINT FSTYPE ro.
- QEMU integration test with a disposable ext4 disk image for device discovery, mount, and unmount.
- Initial local package manager with install, list, info, and remove commands.
- Package archive path validation and refusal to overwrite existing files.
- QEMU integration test that installs, queries, and removes a test package.

Storage management deliberately does not create partitions or format disks. Destructive disk operations are outside this milestone.

## Package commands\n\n- pkgctl list: list installed packages.\n- pkgctl info NAME: show installed package metadata.\n- pkgctl install PACKAGE.apkg: install a local Apin package archive.\n- pkgctl remove NAME: remove a package and its recorded files.\n\nPackages use a gzip-compressed tar archive containing a manifest and a payload/ directory. The initial package manager is local-only: repository synchronization, dependency resolution, cryptographic signatures, and rollback are not implemented. Install only packages from sources you trust.\n\n## Storage commands

- storctl list: list detected disks and partitions.
- storctl filesystems: show kernel-supported filesystems.
- storctl mounts: show mounted filesystems.
- storctl usage: show filesystem capacity and usage.
- storctl mount /dev/vda /mnt/data ext4: mount an ext4 filesystem.
- storctl mount /dev/vdb1 /mnt/backup ext4 ro: mount ext4 read-only.
- storctl umount /mnt/data: unmount a mounted filesystem.

Supported filesystem types are ext4, vfat, and iso9660, subject to kernel support.

The network manager currently targets wired Ethernet interfaces and DHCP. Static addressing, Wi-Fi, VLANs, and persistent network profiles are not implemented yet.

## User and account management

The initial account database includes a locked `root` password and a non-login `nobody` account. Account files are installed with restrictive permissions for `/etc/shadow`.

BusyBox provides the initial account commands: `adduser`, `addgroup`, `passwd`, `id`, and `su`. The QEMU integration test creates a temporary test account and verifies that its password is locked. No default user password is configured. The serial-console development shell still starts as root; remote login is not enabled in this milestone.

## Build requirements

A Linux build host with make, GCC, binutils, bc, bison, flex, libelf-dev, libssl-dev, cpio, gzip, wget, and QEMU (qemu-system-x86) is required.

Run make help to see the available build and test targets.

This is an early development project, not a production-ready server distribution.
