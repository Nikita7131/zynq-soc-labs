# Generate FSBL and Linux device tree from the exported XSA
# Usage: xsct scripts/gen_fsbl_dts.tcl
set root [file normalize [file dirname [info script]]/..]
set xsa  $root/export/system.xsa
set out  $root/build
file mkdir $out

hsi::open_hw_design $xsa

# FSBL (replaces "Launch SDK" step from the guide)
hsi::generate_app -os standalone -proc ps7_cortexa9_0 -app zynq_fsbl \
  -compile -sw fsbl -dir $out/fsbl

# Device tree (what PetaLinux does internally)
hsi::set_repo_path $root/sw/device-tree-xlnx
hsi::create_sw_design device-tree -os device_tree -proc ps7_cortexa9_0
hsi::set_property CONFIG.kernel_version {2025.2} [hsi::get_os]
hsi::set_property CONFIG.bootargs {console=ttyPS0,115200 earlycon root=/dev/mmcblk0p2 rw rootwait} [hsi::get_os]
hsi::set_property CONFIG.console_device {ps7_uart_0} [hsi::get_os]
hsi::generate_target -dir $out/dts
hsi::close_hw_design [hsi::current_hw_design]
puts "DONE"
