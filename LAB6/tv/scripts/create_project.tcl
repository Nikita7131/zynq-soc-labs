# Lab 6, part 2 on Smart ZYNQ SP: video system without a processor (counterpart of the
# Terasic DE1_SoC_TV project): video generator -> black-and-white / negative -> HDMI.
# Run from tv/:  vivado -mode batch -source scripts/create_project.tcl
set root [file normalize [file dirname [info script]]/..]
create_project tv $root/vivado -part xc7z020clg484-2 -force
set_property target_language Verilog [current_project]
add_files -norecurse [list $root/src/tv_top.v $root/src/dvi_tx.v $root/src/tm1637.v]
add_files -fileset constrs_1 -norecurse $root/constraints/smart_zynq_sp_tv.xdc
set_property top tv_top [current_fileset]
update_compile_order -fileset sources_1
launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "impl_1 failed" }
file mkdir $root/export
file copy -force $root/vivado/tv.runs/impl_1/tv_top.bit $root/export/tv.bit
open_run impl_1
report_utilization -file $root/export/utilization.txt
report_timing_summary -file $root/export/timing.txt
puts "BUILD OK"
