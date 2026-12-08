#!/bin/bash
# Buildroot rootfs for Lab 7 (output in build/buildroot, rootfs.tar for make_sdcard.sh)
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
make -C "$ROOT/sw/buildroot" O="$ROOT/build/buildroot" BR2_DEFCONFIG="$ROOT/rootfs/smartzynq_rootfs_defconfig" defconfig
make -C "$ROOT/sw/buildroot" O="$ROOT/build/buildroot" all
echo BUILD_ROOTFS_OK
