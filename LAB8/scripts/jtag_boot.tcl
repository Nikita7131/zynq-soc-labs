# xsdb scripts/jtag_boot.tcl : boot Lab 7 Linux over JTAG without touching the SD card
# (bitstream, ps7_init, U-Boot; zImage, DTB and the initramfs go straight to DDR).
# Then in U-Boot (UART): stop ; run lab7boot   (scripts/jtag_boot.sh does both)
set root [file normalize [file dirname [info script]]/..]
set img  $root/images
connect
catch { jtag targets -set -filter {name =~ "*SMT2*" || name =~ "*Digilent*"}; jtag frequency 2000000 }
targets -set -nocase -filter {name =~ "APU*"}
rst -system
# halt CPU0 at once: the boot straps select SD, and BootROM would start whatever is on the card
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
for {set i 0} {$i < 50} {incr i} {
    catch {stop}
    if {[string match "*Stopped*" [state]]} break
    after 10
}
puts "CPU0 halted after reset, [rrd pc]"
after 300
targets -set -nocase -filter {name =~ "xc7z020*"}
fpga -file $img/system.bit
targets -set -nocase -filter {name =~ "APU*"}
source $root/export/hw/ps7_init.tcl
ps7_init
ps7_post_config
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
catch {stop}
dow -data $img/system.dtb 0x00100000
dow -data $img/system.dtb 0x02A00000
dow -data $img/zImage     0x03000000
dow -data $root/build/buildroot/images/rootfs.cpio.gz 0x06000000
dow $img/u-boot.elf
con
puts "JTAG_BOOT_LOADED"
