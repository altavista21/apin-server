#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT}/build"
DOWNLOADS="${BUILD_DIR}/downloads"
SRC="${BUILD_DIR}/src"
ROOTFS="${BUILD_DIR}/rootfs"

KERNEL_VERSION="${KERNEL_VERSION:-6.18.71}"
BUSYBOX_VERSION="${BUSYBOX_VERSION:-1.37.0}"
JOBS="${JOBS:-2}"

mkdir -p "$DOWNLOADS" "$SRC" "$ROOTFS"/{bin,sbin,etc,proc,sys,dev,dev/pts,run,tmp}

fetch() {
  local url="$1" output="$2"
  if [[ ! -s "$output" ]]; then
    echo "Downloading $(basename "$output")"
    wget --https-only --tries=3 --timeout=30 -O "$output" "$url"
  fi
}

fetch "https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-${KERNEL_VERSION}.tar.xz" "$DOWNLOADS/linux-${KERNEL_VERSION}.tar.xz"
fetch "https://busybox.net/downloads/busybox-${BUSYBOX_VERSION}.tar.bz2" "$DOWNLOADS/busybox-${BUSYBOX_VERSION}.tar.bz2"

if [[ ! -d "$SRC/linux-${KERNEL_VERSION}" ]]; then
  tar -xf "$DOWNLOADS/linux-${KERNEL_VERSION}.tar.xz" -C "$SRC"
fi
if [[ ! -d "$SRC/busybox-${BUSYBOX_VERSION}" ]]; then
  tar -xf "$DOWNLOADS/busybox-${BUSYBOX_VERSION}.tar.bz2" -C "$SRC"
fi

KERNEL_SRC="$SRC/linux-${KERNEL_VERSION}"
BUSYBOX_SRC="$SRC/busybox-${BUSYBOX_VERSION}"

make -C "$KERNEL_SRC" O="$BUILD_DIR/kernel" x86_64_defconfig
(
  cd "$KERNEL_SRC"
  ./scripts/kconfig/merge_config.sh -O "$BUILD_DIR/kernel" \
    "$BUILD_DIR/kernel/.config" "$ROOT/config/kernel.fragment"
)
make -C "$KERNEL_SRC" O="$BUILD_DIR/kernel" olddefconfig
make -C "$KERNEL_SRC" O="$BUILD_DIR/kernel" -j"$JOBS" bzImage

make -C "$BUSYBOX_SRC" defconfig
sed -i 's/^# CONFIG_STATIC is not set/CONFIG_STATIC=y/' "$BUSYBOX_SRC/.config"
sed -i 's/^CONFIG_TC=y/# CONFIG_TC is not set/' "$BUSYBOX_SRC/.config"
sed -i -E 's/^# (CONFIG_IFCONFIG|CONFIG_ROUTE|CONFIG_UDHCPC|CONFIG_NSLOOKUP) is not set/\1=y/' "$BUSYBOX_SRC/.config"
sed -i -E 's/^# (CONFIG_FEATURE_SHADOWPASSWDS|CONFIG_USE_BB_PWD_GRP|CONFIG_USE_BB_SHADOW|CONFIG_USE_BB_CRYPT|CONFIG_USE_BB_CRYPT_SHA|CONFIG_ADDUSER|CONFIG_ADDGROUP|CONFIG_FEATURE_ADDUSER_TO_GROUP|CONFIG_PASSWD|CONFIG_SU|CONFIG_ID) is not set/\1=y/' "$BUSYBOX_SRC/.config"
grep -q '^CONFIG_ADDUSER=ymake -C "$BUSYBOX_SRC" -j"$JOBS"
make -C "$BUSYBOX_SRC" CONFIG_PREFIX="$ROOTFS" install

install -D -m 0755 "$ROOT/rootfs/init" "$ROOTFS/init"
install -D -m 0644 "$ROOT/rootfs/etc/passwd" "$ROOTFS/etc/passwd"
install -D -m 0644 "$ROOT/rootfs/etc/group" "$ROOTFS/etc/group"
install -D -m 0600 "$ROOT/rootfs/etc/shadow" "$ROOTFS/etc/shadow"
install -D -m 0755 "$ROOT/rootfs/etc/rcS" "$ROOTFS/etc/rcS"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/heartbeat" "$ROOTFS/etc/init.d/heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S01heartbeat" "$ROOTFS/etc/init.d/S01heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/network" "$ROOTFS/etc/init.d/network"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S02network" "$ROOTFS/etc/init.d/S02network"
install -D -m 0755 "$ROOT/rootfs/etc/udhcpc.script" "$ROOTFS/etc/udhcpc.script"
install -D -m 0755 "$ROOT/rootfs/sbin/service" "$ROOTFS/sbin/service"
install -D -m 0755 "$ROOT/rootfs/sbin/netctl" "$ROOTFS/sbin/netctl"
install -D -m 0755 "$ROOT/rootfs/sbin/storctl" "$ROOTFS/sbin/storctl"
install -D -m 0755 "$ROOT/rootfs/sbin/pkgctl" "$ROOTFS/sbin/pkgctl"
mkdir -p "$ROOTFS/var/cache/apin-pkg" "$ROOTFS/var/lib/apin-pkg/installed"
PACKAGE_DIR="$BUILD_DIR/package-hello"
rm -rf "$PACKAGE_DIR"
mkdir -p "$PACKAGE_DIR/payload/usr/share/apin-pkg"
cat > "$PACKAGE_DIR/manifest" <<'EOF'
NAME=hello
VERSION=1.0
DESCRIPTION=Apin Server package manager test
EOF
printf '%s\n' 'Hello from the Apin Server package manager.' > "$PACKAGE_DIR/payload/usr/share/apin-pkg/hello.txt"
tar -czf "$ROOTFS/var/cache/apin-pkg/hello-1.0.apkg" -C "$PACKAGE_DIR" manifest payload
mkdir -p "$ROOTFS/dev" "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/run" "$ROOTFS/tmp"
chmod 1777 "$ROOTFS/tmp"

(
  cd "$ROOTFS"
  find . -print0 | cpio --null -ov --format=newc 2>"$BUILD_DIR/initramfs-cpio.log" | gzip -9 > "$BUILD_DIR/initramfs.cpio.gz"
)
cp "$BUILD_DIR/kernel/arch/x86/boot/bzImage" "$BUILD_DIR/bzImage"

echo "Build complete:"
echo "  Kernel:   $BUILD_DIR/bzImage"
echo "  Initramfs:$BUILD_DIR/initramfs.cpio.gz"
 "$BUSYBOX_SRC/.config"
grep -q '^CONFIG_ADDGROUP=ymake -C "$BUSYBOX_SRC" -j"$JOBS"
make -C "$BUSYBOX_SRC" CONFIG_PREFIX="$ROOTFS" install

install -D -m 0755 "$ROOT/rootfs/init" "$ROOTFS/init"
install -D -m 0644 "$ROOT/rootfs/etc/passwd" "$ROOTFS/etc/passwd"
install -D -m 0644 "$ROOT/rootfs/etc/group" "$ROOTFS/etc/group"
install -D -m 0600 "$ROOT/rootfs/etc/shadow" "$ROOTFS/etc/shadow"
install -D -m 0755 "$ROOT/rootfs/etc/rcS" "$ROOTFS/etc/rcS"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/heartbeat" "$ROOTFS/etc/init.d/heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S01heartbeat" "$ROOTFS/etc/init.d/S01heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/network" "$ROOTFS/etc/init.d/network"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S02network" "$ROOTFS/etc/init.d/S02network"
install -D -m 0755 "$ROOT/rootfs/etc/udhcpc.script" "$ROOTFS/etc/udhcpc.script"
install -D -m 0755 "$ROOT/rootfs/sbin/service" "$ROOTFS/sbin/service"
install -D -m 0755 "$ROOT/rootfs/sbin/netctl" "$ROOTFS/sbin/netctl"
install -D -m 0755 "$ROOT/rootfs/sbin/storctl" "$ROOTFS/sbin/storctl"
install -D -m 0755 "$ROOT/rootfs/sbin/pkgctl" "$ROOTFS/sbin/pkgctl"
mkdir -p "$ROOTFS/var/cache/apin-pkg" "$ROOTFS/var/lib/apin-pkg/installed"
PACKAGE_DIR="$BUILD_DIR/package-hello"
rm -rf "$PACKAGE_DIR"
mkdir -p "$PACKAGE_DIR/payload/usr/share/apin-pkg"
cat > "$PACKAGE_DIR/manifest" <<'EOF'
NAME=hello
VERSION=1.0
DESCRIPTION=Apin Server package manager test
EOF
printf '%s\n' 'Hello from the Apin Server package manager.' > "$PACKAGE_DIR/payload/usr/share/apin-pkg/hello.txt"
tar -czf "$ROOTFS/var/cache/apin-pkg/hello-1.0.apkg" -C "$PACKAGE_DIR" manifest payload
mkdir -p "$ROOTFS/dev" "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/run" "$ROOTFS/tmp"
chmod 1777 "$ROOTFS/tmp"

(
  cd "$ROOTFS"
  find . -print0 | cpio --null -ov --format=newc 2>"$BUILD_DIR/initramfs-cpio.log" | gzip -9 > "$BUILD_DIR/initramfs.cpio.gz"
)
cp "$BUILD_DIR/kernel/arch/x86/boot/bzImage" "$BUILD_DIR/bzImage"

echo "Build complete:"
echo "  Kernel:   $BUILD_DIR/bzImage"
echo "  Initramfs:$BUILD_DIR/initramfs.cpio.gz"
 "$BUSYBOX_SRC/.config"
grep -q '^CONFIG_PASSWD=ymake -C "$BUSYBOX_SRC" -j"$JOBS"
make -C "$BUSYBOX_SRC" CONFIG_PREFIX="$ROOTFS" install

install -D -m 0755 "$ROOT/rootfs/init" "$ROOTFS/init"
install -D -m 0644 "$ROOT/rootfs/etc/passwd" "$ROOTFS/etc/passwd"
install -D -m 0644 "$ROOT/rootfs/etc/group" "$ROOTFS/etc/group"
install -D -m 0600 "$ROOT/rootfs/etc/shadow" "$ROOTFS/etc/shadow"
install -D -m 0755 "$ROOT/rootfs/etc/rcS" "$ROOTFS/etc/rcS"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/heartbeat" "$ROOTFS/etc/init.d/heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S01heartbeat" "$ROOTFS/etc/init.d/S01heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/network" "$ROOTFS/etc/init.d/network"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S02network" "$ROOTFS/etc/init.d/S02network"
install -D -m 0755 "$ROOT/rootfs/etc/udhcpc.script" "$ROOTFS/etc/udhcpc.script"
install -D -m 0755 "$ROOT/rootfs/sbin/service" "$ROOTFS/sbin/service"
install -D -m 0755 "$ROOT/rootfs/sbin/netctl" "$ROOTFS/sbin/netctl"
install -D -m 0755 "$ROOT/rootfs/sbin/storctl" "$ROOTFS/sbin/storctl"
install -D -m 0755 "$ROOT/rootfs/sbin/pkgctl" "$ROOTFS/sbin/pkgctl"
mkdir -p "$ROOTFS/var/cache/apin-pkg" "$ROOTFS/var/lib/apin-pkg/installed"
PACKAGE_DIR="$BUILD_DIR/package-hello"
rm -rf "$PACKAGE_DIR"
mkdir -p "$PACKAGE_DIR/payload/usr/share/apin-pkg"
cat > "$PACKAGE_DIR/manifest" <<'EOF'
NAME=hello
VERSION=1.0
DESCRIPTION=Apin Server package manager test
EOF
printf '%s\n' 'Hello from the Apin Server package manager.' > "$PACKAGE_DIR/payload/usr/share/apin-pkg/hello.txt"
tar -czf "$ROOTFS/var/cache/apin-pkg/hello-1.0.apkg" -C "$PACKAGE_DIR" manifest payload
mkdir -p "$ROOTFS/dev" "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/run" "$ROOTFS/tmp"
chmod 1777 "$ROOTFS/tmp"

(
  cd "$ROOTFS"
  find . -print0 | cpio --null -ov --format=newc 2>"$BUILD_DIR/initramfs-cpio.log" | gzip -9 > "$BUILD_DIR/initramfs.cpio.gz"
)
cp "$BUILD_DIR/kernel/arch/x86/boot/bzImage" "$BUILD_DIR/bzImage"

echo "Build complete:"
echo "  Kernel:   $BUILD_DIR/bzImage"
echo "  Initramfs:$BUILD_DIR/initramfs.cpio.gz"
 "$BUSYBOX_SRC/.config"
grep -q '^CONFIG_SU=ymake -C "$BUSYBOX_SRC" -j"$JOBS"
make -C "$BUSYBOX_SRC" CONFIG_PREFIX="$ROOTFS" install

install -D -m 0755 "$ROOT/rootfs/init" "$ROOTFS/init"
install -D -m 0644 "$ROOT/rootfs/etc/passwd" "$ROOTFS/etc/passwd"
install -D -m 0644 "$ROOT/rootfs/etc/group" "$ROOTFS/etc/group"
install -D -m 0600 "$ROOT/rootfs/etc/shadow" "$ROOTFS/etc/shadow"
install -D -m 0755 "$ROOT/rootfs/etc/rcS" "$ROOTFS/etc/rcS"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/heartbeat" "$ROOTFS/etc/init.d/heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S01heartbeat" "$ROOTFS/etc/init.d/S01heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/network" "$ROOTFS/etc/init.d/network"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S02network" "$ROOTFS/etc/init.d/S02network"
install -D -m 0755 "$ROOT/rootfs/etc/udhcpc.script" "$ROOTFS/etc/udhcpc.script"
install -D -m 0755 "$ROOT/rootfs/sbin/service" "$ROOTFS/sbin/service"
install -D -m 0755 "$ROOT/rootfs/sbin/netctl" "$ROOTFS/sbin/netctl"
install -D -m 0755 "$ROOT/rootfs/sbin/storctl" "$ROOTFS/sbin/storctl"
install -D -m 0755 "$ROOT/rootfs/sbin/pkgctl" "$ROOTFS/sbin/pkgctl"
mkdir -p "$ROOTFS/var/cache/apin-pkg" "$ROOTFS/var/lib/apin-pkg/installed"
PACKAGE_DIR="$BUILD_DIR/package-hello"
rm -rf "$PACKAGE_DIR"
mkdir -p "$PACKAGE_DIR/payload/usr/share/apin-pkg"
cat > "$PACKAGE_DIR/manifest" <<'EOF'
NAME=hello
VERSION=1.0
DESCRIPTION=Apin Server package manager test
EOF
printf '%s\n' 'Hello from the Apin Server package manager.' > "$PACKAGE_DIR/payload/usr/share/apin-pkg/hello.txt"
tar -czf "$ROOTFS/var/cache/apin-pkg/hello-1.0.apkg" -C "$PACKAGE_DIR" manifest payload
mkdir -p "$ROOTFS/dev" "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/run" "$ROOTFS/tmp"
chmod 1777 "$ROOTFS/tmp"

(
  cd "$ROOTFS"
  find . -print0 | cpio --null -ov --format=newc 2>"$BUILD_DIR/initramfs-cpio.log" | gzip -9 > "$BUILD_DIR/initramfs.cpio.gz"
)
cp "$BUILD_DIR/kernel/arch/x86/boot/bzImage" "$BUILD_DIR/bzImage"

echo "Build complete:"
echo "  Kernel:   $BUILD_DIR/bzImage"
echo "  Initramfs:$BUILD_DIR/initramfs.cpio.gz"
 "$BUSYBOX_SRC/.config"
make -C "$BUSYBOX_SRC" oldconfig </dev/null
make -C "$BUSYBOX_SRC" -j"$JOBS"
make -C "$BUSYBOX_SRC" CONFIG_PREFIX="$ROOTFS" install

install -D -m 0755 "$ROOT/rootfs/init" "$ROOTFS/init"
install -D -m 0644 "$ROOT/rootfs/etc/passwd" "$ROOTFS/etc/passwd"
install -D -m 0644 "$ROOT/rootfs/etc/group" "$ROOTFS/etc/group"
install -D -m 0600 "$ROOT/rootfs/etc/shadow" "$ROOTFS/etc/shadow"
install -D -m 0755 "$ROOT/rootfs/etc/rcS" "$ROOTFS/etc/rcS"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/heartbeat" "$ROOTFS/etc/init.d/heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S01heartbeat" "$ROOTFS/etc/init.d/S01heartbeat"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/network" "$ROOTFS/etc/init.d/network"
install -D -m 0755 "$ROOT/rootfs/etc/init.d/S02network" "$ROOTFS/etc/init.d/S02network"
install -D -m 0755 "$ROOT/rootfs/etc/udhcpc.script" "$ROOTFS/etc/udhcpc.script"
install -D -m 0755 "$ROOT/rootfs/sbin/service" "$ROOTFS/sbin/service"
install -D -m 0755 "$ROOT/rootfs/sbin/netctl" "$ROOTFS/sbin/netctl"
install -D -m 0755 "$ROOT/rootfs/sbin/storctl" "$ROOTFS/sbin/storctl"
install -D -m 0755 "$ROOT/rootfs/sbin/pkgctl" "$ROOTFS/sbin/pkgctl"
mkdir -p "$ROOTFS/var/cache/apin-pkg" "$ROOTFS/var/lib/apin-pkg/installed"
PACKAGE_DIR="$BUILD_DIR/package-hello"
rm -rf "$PACKAGE_DIR"
mkdir -p "$PACKAGE_DIR/payload/usr/share/apin-pkg"
cat > "$PACKAGE_DIR/manifest" <<'EOF'
NAME=hello
VERSION=1.0
DESCRIPTION=Apin Server package manager test
EOF
printf '%s\n' 'Hello from the Apin Server package manager.' > "$PACKAGE_DIR/payload/usr/share/apin-pkg/hello.txt"
tar -czf "$ROOTFS/var/cache/apin-pkg/hello-1.0.apkg" -C "$PACKAGE_DIR" manifest payload
mkdir -p "$ROOTFS/dev" "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/run" "$ROOTFS/tmp"
chmod 1777 "$ROOTFS/tmp"

(
  cd "$ROOTFS"
  find . -print0 | cpio --null -ov --format=newc 2>"$BUILD_DIR/initramfs-cpio.log" | gzip -9 > "$BUILD_DIR/initramfs.cpio.gz"
)
cp "$BUILD_DIR/kernel/arch/x86/boot/bzImage" "$BUILD_DIR/bzImage"

echo "Build complete:"
echo "  Kernel:   $BUILD_DIR/bzImage"
echo "  Initramfs:$BUILD_DIR/initramfs.cpio.gz"
