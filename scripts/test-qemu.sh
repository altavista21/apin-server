#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT}/build"
LOG="${BUILD_DIR}/qemu-boot.log"
DISK_IMAGE="${BUILD_DIR}/storage-test.img"
QEMU="${QEMU:-qemu-system-x86_64}"

[[ -s "$BUILD_DIR/bzImage" ]] || { echo "Kernel image missing. Run make build first."; exit 1; }
[[ -s "$BUILD_DIR/initramfs.cpio.gz" ]] || { echo "Initramfs missing. Run make build first."; exit 1; }
command -v "$QEMU" >/dev/null 2>&1 || { echo "QEMU executable not found: $QEMU"; exit 1; }
command -v mkfs.ext4 >/dev/null 2>&1 || { echo "mkfs.ext4 is required for the storage integration test."; exit 1; }
rm -f "$DISK_IMAGE"
truncate -s 32M "$DISK_IMAGE"
mkfs.ext4 -F -q "$DISK_IMAGE"

set +e
timeout --signal=TERM 60s "$QEMU" \
  -machine accel=tcg \
  -m 512M \
  -smp 2 \
  -kernel "$BUILD_DIR/bzImage" \
  -initrd "$BUILD_DIR/initramfs.cpio.gz" \
  -append "console=ttyS0,115200 panic=1 apin.ci=1" \
  -display none \
  -serial stdio \
  -monitor none \
  -netdev user,id=net0 \
  -device virtio-net-pci,netdev=net0 \
  -drive file="$DISK_IMAGE",if=virtio,format=raw \
  -no-reboot >"$LOG" 2>&1
status=$?
set -e

cat "$LOG"
for marker in \
  APIN_SERVER_BOOT_OK \
  APIN_SERVER_SERVICE_START_OK \
  APIN_SERVER_NETWORK_DHCP_OK \
  APIN_SERVER_NETWORK_STOP_OK \
  APIN_SERVER_STORAGE_DEVICE_OK \
  APIN_SERVER_STORAGE_MOUNT_OK \
  APIN_SERVER_STORAGE_UNMOUNT_OK \
  APIN_SERVER_PACKAGE_INSTALL_OK \
  APIN_SERVER_PACKAGE_LIST_OK \
  APIN_SERVER_PACKAGE_INFO_OK \
  APIN_SERVER_PACKAGE_REMOVE_OK \
  APIN_SERVER_SERVICE_STOP_OK \
  APIN_SERVER_SHELL_OK \
  APIN_SERVER_CI_SHUTDOWN; do
  if ! grep -q "$marker" "$LOG"; then
    echo "QEMU network boot test did not reach required marker: $marker"
    exit 1
  fi
done

if [[ "$status" -ne 0 && "$status" -ne 124 ]]; then
  echo "QEMU exited unexpectedly with status $status."
  exit "$status"
fi

echo "QEMU boot, services, DHCP, storage, and package manager integration test: PASS"
