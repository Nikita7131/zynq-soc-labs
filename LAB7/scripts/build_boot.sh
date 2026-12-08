#!/bin/bash
# Build device tree, U-Boot, Linux kernel and BOOT.BIN for Smart ZYNQ SP.
# Run after: vivado ... create_project.tcl ; xsct gen_fsbl_dts.tcl
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
B=$ROOT/build
OUT=$ROOT/images
mkdir -p "$OUT"
JOBS=$(nproc)

source /opt/Xilinx/2025.2/Vitis/settings64.sh >/dev/null
export ARCH=arm
export CROSS_COMPILE=arm-linux-gnueabihf-
export PATH=/opt/Xilinx/2025.2/gnu/aarch32/lin/gcc-arm-linux-gnueabi/bin:$PATH

# ---- device tree -------------------------------------------------------
cp "$ROOT/dts/system-user.dtsi" "$B/dts/"
grep -q system-user.dtsi "$B/dts/system-top.dts" || \
  echo '#include "system-user.dtsi"' >> "$B/dts/system-top.dts"
cpp -nostdinc -undef -x assembler-with-cpp -I "$B/dts" -I "$B/dts/include" \
  "$B/dts/system-top.dts" -o "$B/system.dts.pp"
dtc -I dts -O dtb -@ -o "$OUT/system.dtb" "$B/system.dts.pp"

# ---- U-Boot ------------------------------------------------------------
cd "$ROOT/sw/u-boot-xlnx"
make xilinx_zynq_virt_defconfig
# Noise on the EMIO UART RX during reset aborted autoboot; only "stop" aborts it now.
./scripts/config --enable PHY_XILINX_GMII2RGMII \
                 --enable PHY_REALTEK \
                 --enable AUTOBOOT_KEYED \
                 --set-str AUTOBOOT_PROMPT "Autoboot in %d s, type 'stop' to abort\\n" \
                 --set-str AUTOBOOT_STOP_STR "stop"
make olddefconfig
make -j"$JOBS"
cp u-boot.elf "$OUT/u-boot.elf"

# ---- Linux kernel ------------------------------------------------------
cd "$ROOT/sw/linux-xlnx"
# xgmiitorgmii must also program duplex, or 100 Mb/s RX fails (converter stays half duplex)
for p in "$ROOT"/patches/linux-*.patch; do
  patch -p1 -N --dry-run -s < "$p" >/dev/null 2>&1 && patch -p1 -N -s < "$p"
done
make xilinx_zynq_defconfig
./scripts/config --enable XILINX_GMII2RGMII --enable REALTEK_PHY \
                 --enable USB_CHIPIDEA --enable USB_CHIPIDEA_HOST --enable USB_CHIPIDEA_UDC \
                 --enable USB_GADGET --enable USB_LIBCOMPOSITE --enable USB_ETH \
                 --enable USB_ULPI --enable NOP_USB_XCEIV \
                 --enable USB_STORAGE --enable EXT4_FS --enable DEVTMPFS_MOUNT
make olddefconfig
make -j"$JOBS" zImage
cp arch/arm/boot/zImage "$OUT/zImage"

# ---- boot script (U-Boot distro boot finds boot.scr on FAT partition) --
cat > "$B/boot.cmd" <<'EOF'
setenv bootargs console=ttyPS0,115200 earlycon root=/dev/mmcblk0p2 rw rootwait g_ether.dev_addr=02:de:10:00:00:01 g_ether.host_addr=02:de:10:00:00:02
fatload mmc 0:1 0x03000000 zImage
fatload mmc 0:1 0x02A00000 system.dtb
bootz 0x03000000 - 0x02A00000
EOF
mkimage -A arm -T script -C none -n "Smart ZYNQ Lab7 boot" -d "$B/boot.cmd" "$OUT/boot.scr"

# ---- BOOT.BIN (FSBL + bitstream + U-Boot + DTB@0x100000) -------------
# U-Boot must come before the DTB: FSBL hands off to the first PS partition.
cp "$B/fsbl/executable.elf" "$OUT/fsbl.elf"
cp "$ROOT/export/system.bit" "$OUT/system.bit"
cat > "$B/boot.bif" <<EOF
the_ROM_image:
{
  [bootloader] $OUT/fsbl.elf
  $OUT/system.bit
  $OUT/u-boot.elf
  [load=0x100000] $OUT/system.dtb
}
EOF
bootgen -arch zynq -image "$B/boot.bif" -o "$OUT/BOOT.BIN" -w on
ls -la "$OUT"
echo BUILD_BOOT_OK
