# xsdb scripts/jtag_linux.tcl : boot Lab 8 Linux over JTAG straight into the kernel (no U-Boot):
# bitstream, ps7_init, zImage, initramfs and a DTB whose /chosen carries bootargs and the
# initrd address (images/system_jtag.dtb, made with fdtput), then r0=0, r1=~0, r2=DTB, pc=zImage.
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
after 300
targets -set -nocase -filter {name =~ "xc7z020*"}
fpga -file $img/system.bit
targets -set -nocase -filter {name =~ "APU*"}
source $root/export/hw/ps7_init.tcl
ps7_init
ps7_post_config
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
catch {stop}
dow -data $img/system_jtag.dtb 0x02A00000
dow -data $img/zImage          0x03000000
dow -data $root/build/buildroot/images/rootfs.cpio.gz 0x06000000
rwr r0 0
rwr r1 0xFFFFFFFF
rwr r2 0x02A00000
rwr cpsr 0x1D3
rwr pc 0x03000000
con
puts "JTAG_LINUX_STARTED"
