#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT}/build"
LOG="${BUILD_DIR}/qemu-boot.log"
QEMU="${QEMU:-qemu-system-x86_64}"

[[ -s "$BUILD_DIR/bzImage" ]] || { echo "Kernel image missing. Run make build first."; exit 1; }
[[ -s "$BUILD_DIR/initramfs.cpio.gz" ]] || { echo "Initramfs missing. Run make build first."; exit 1; }
command -v "$QEMU" >/dev/null 2>&1 || { echo "QEMU executable not found: $QEMU"; exit 1; }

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
  -no-reboot >"$LOG" 2>&1
status=$?
set -e

cat "$LOG"
if ! grep -q "APIN_SERVER_BOOT_OK" "$LOG"; then
  echo "QEMU did not reach the Apin Server init milestone."
  exit 1
fi
if ! grep -q "APIN_SERVER_SHELL_OK" "$LOG"; then
  echo "BusyBox shell smoke test did not pass."
  exit 1
fi
if ! grep -q "APIN_SERVER_CI_SHUTDOWN" "$LOG"; then
  echo "Init did not reach the clean CI shutdown path."
  exit 1
fi
if [[ "$status" -ne 0 && "$status" -ne 124 ]]; then
  echo "QEMU exited unexpectedly with status $status."
  exit "$status"
fi

echo "QEMU boot test: PASS"
