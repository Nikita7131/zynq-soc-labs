#!/bin/bash
# Partition and write the SD card (hellofpga Petalinux chapter 3):
#   p1: 512MB FAT32 "BOOT"  -> BOOT.BIN, boot.scr, zImage, system.dtb
#   p2: rest ext4 "rootfs"  -> rootfs.tar
# Usage: sudo scripts/make_sdcard.sh /dev/sdX     (ALL DATA ON THE CARD IS ERASED)
set -euo pipefail
DEV=${1:?usage: sudo $0 /dev/sdX}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
IMG=$ROOT/images
RFS=$ROOT/build/buildroot/images/rootfs.tar

[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
[ -b "$DEV" ] || { echo "$DEV is not a block device"; exit 1; }
case "$DEV" in /dev/nvme*) echo "refusing to touch $DEV"; exit 1;; esac
name=$(basename "$DEV")
if [ "$(cat /sys/block/$name/removable 2>/dev/null)" != 1 ] && \
   [ "$(lsblk -dno TRAN "$DEV")" != usb ] && [[ "$name" != mmcblk* ]]; then
  echo "$DEV is not removable/USB - refusing"; exit 1
fi
for f in BOOT.BIN boot.scr zImage system.dtb; do [ -f "$IMG/$f" ] || { echo "missing $IMG/$f"; exit 1; }; done
[ -f "$RFS" ] || { echo "missing $RFS"; exit 1; }

lsblk -o NAME,SIZE,MODEL,TRAN "$DEV"
read -r -p "ERASE everything on $DEV? type YES: " ans
[ "$ans" = YES ] || exit 1

umount "${DEV}"* 2>/dev/null || true
wipefs -a "$DEV"
parted -s "$DEV" mklabel msdos \
  mkpart primary fat32 1MiB 513MiB \
  mkpart primary ext4 513MiB 100%
partprobe "$DEV"; sleep 2
case "$name" in mmcblk*|nvme*) P1=${DEV}p1; P2=${DEV}p2;; *) P1=${DEV}1; P2=${DEV}2;; esac
mkfs.vfat -F 32 -n BOOT "$P1"
mkfs.ext4 -F -L rootfs "$P2"

M=$(mktemp -d)
mkdir -p "$M/boot" "$M/rootfs"
mount "$P1" "$M/boot"
mount "$P2" "$M/rootfs"
cp "$IMG"/{BOOT.BIN,boot.scr,zImage,system.dtb} "$M/boot/"
tar xf "$RFS" -C "$M/rootfs"
sync
umount "$M/boot" "$M/rootfs"
rmdir "$M/boot" "$M/rootfs" "$M"
echo "SD_CARD_OK - insert into board, set DIP switch to SD boot, press POR"
