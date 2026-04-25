#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

KERNEL="${1:-zig-out/bin/zig-os}"
BOOT_IMG="zig-out/boot.img"

mkdir -p zig-out/bin

# Create GRUB boot directory
rm -rf /tmp/zig-os-boot
mkdir -p /tmp/zig-os-boot/boot/grub
cp "$KERNEL" /tmp/zig-os-boot/boot/

cat > /tmp/zig-os-boot/boot/grub/grub.cfg <<'GRUBCFG'
serial --speed=115200 --unit=0
terminal_input serial
terminal_output serial
multiboot2 /boot/zig-os
boot
GRUBCFG

# Build memdisk
cd /tmp/zig-os-boot && tar cf /tmp/zig-os-memdisk.tar boot
cd "$SCRIPT_DIR"

# Build GRUB core image
grub-mkimage -O i386-pc -o /tmp/zig-os-core.img -p "" -m /tmp/zig-os-memdisk.tar \
  biosdisk multiboot2 normal configfile tar memdisk serial echo

# Create boot disk
cat /usr/lib/grub/i386-pc/boot.img /tmp/zig-os-core.img > /tmp/zig-os-grub.img
dd if=/dev/zero of="$BOOT_IMG" bs=512 count=131072 status=none
dd if=/tmp/zig-os-grub.img of="$BOOT_IMG" conv=notrunc status=none

# Run QEMU
exec qemu-system-x86_64 -drive "file=$BOOT_IMG,format=raw" \
  -nographic -no-reboot -no-shutdown "$@"
