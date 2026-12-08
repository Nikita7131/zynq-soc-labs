# Lab 2 on Smart ZYNQ SP: system "embedded_system" with the own component
# reg32_component (scripts/package_ip.tcl must have run first).
#   Nios II + on-chip memory        -> MicroBlaze + 8 KB LMB BRAM + MDM (as in Lab 1)
#   reg32_avalon_interface_0        -> reg32_axi_interface_0 (AXI4-Lite), Q_export -> to_hex
#   PIO switches (self-study task 2) -> AXI GPIO switches (8 buttons)
# Builds two bitstreams: DIGITS=3 (tutorial: HEX0..HEX2) and DIGITS=4 (task 1).
# Run from the project root:  vivado -mode batch -source scripts/create_project.tcl
set root [file normalize [file dirname [info script]]/..]
set part xc7z020clg484-2

create_project component_tutorial $root/vivado -part $part -force
set_property target_language Verilog [current_project]
set_property ip_repo_paths $root/ip_repo [current_project]
update_ip_catalog

create_bd_design embedded_system

create_bd_port -dir I -type clk -freq_hz 50000000 clk_50
create_bd_port -dir I -type rst reset_n
set_property CONFIG.POLARITY ACTIVE_LOW [get_bd_ports reset_n]
create_bd_port -dir I -from 7 -to 0 switches
create_bd_port -dir O -from 31 -to 0 to_hex

# Processor, memory and debug module, configured as in Lab 1
set mb [create_bd_cell -type ip -vlnv xilinx.com:ip:microblaze microblaze_0]
apply_bd_automation -rule xilinx.com:bd_rule:microblaze -config {
  axi_intc {0} axi_periph {Enabled} cache {None} clk {/clk_50 (50 MHz)}
  debug_module {Debug & UART} ecc {None} local_mem {8KB} preset {None}
} $mb
set_property -dict [list CONFIG.C_USE_HW_MUL {1} CONFIG.C_USE_BARREL {0} \
                         CONFIG.C_USE_DIV {0}] $mb
set rst [get_bd_cells -filter {VLNV =~ "*proc_sys_reset*"}]
connect_bd_net [get_bd_ports reset_n] [get_bd_pins $rst/ext_reset_in]

# The own component (tutorial step 14: add reg32_component to the system)
set reg [create_bd_cell -type ip -vlnv kpi.ua:user:reg32_axi_interface:1.0 reg32_axi_interface_0]
# Buttons for self-study task 2
set sw [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio switches]
set_property -dict [list CONFIG.C_GPIO_WIDTH {8} CONFIG.C_ALL_INPUTS {1}] $sw

foreach s [list reg32_axi_interface_0/s_axi switches/S_AXI] {
  apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list \
    Clk_master {Auto} Clk_slave {Auto} Clk_xbar {Auto} \
    Master {/microblaze_0 (Periph)} Slave /$s ddr_seg {Auto} \
    intc_ip {New AXI Interconnect} master_apm {0}] [get_bd_intf_pins $s]
}
# conduit_end -> export "to_hex"
connect_bd_net [get_bd_pins reg32_axi_interface_0/Q_export] [get_bd_ports to_hex]
connect_bd_net [get_bd_ports switches] [get_bd_pins switches/gpio_io_i]

assign_bd_address
# Own component at the usual address of Xilinx custom IP (on Nios II it was 0x0,
# but here 0x0 is the LMB memory the processor starts from)
set_property offset 0x44A00000 [get_bd_addr_segs microblaze_0/Data/SEG_reg32_axi_interface_0_reg0]
regenerate_bd_layout
validate_bd_design
save_bd_design

set f [open $root/address_map.txt w]
foreach seg [get_bd_addr_segs -of_objects [get_bd_addr_spaces microblaze_0/Data]] {
  puts $f [format "%-40s 0x%08X  %s" [get_property NAME $seg] \
    [get_property OFFSET $seg] [get_property RANGE $seg]]
}
close $f
puts "ADDRESS MAP:\n[exec cat $root/address_map.txt]"
if {[info exists ::env(BD_ONLY)]} { exit }

set bd [get_files embedded_system.bd]
generate_target all $bd
make_wrapper -files $bd -top
add_files -norecurse $root/vivado/component_tutorial.gen/sources_1/bd/embedded_system/hdl/embedded_system_wrapper.v
add_files -norecurse [list $root/src/component_tutorial.v $root/src/hex7seg.v $root/src/tm1637.v]
add_files -fileset constrs_1 -norecurse $root/constraints/smart_zynq_sp_lab2.xdc
set_property top component_tutorial [current_fileset]
update_compile_order -fileset sources_1

file mkdir $root/export
# DIGITS=3 first, DIGITS=4 last so the project is left in the task-1 state
foreach digits {3 4} {
  set_property generic DIGITS=$digits [current_fileset]
  reset_run synth_1
  launch_runs impl_1 -to_step write_bitstream -jobs 2
  wait_on_run impl_1
  if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "impl_1 failed (DIGITS=$digits)" }
  file copy -force $root/vivado/component_tutorial.runs/impl_1/component_tutorial.bit \
                   $root/export/component_tutorial_${digits}digits.bit
}
write_hw_platform -fixed -include_bit -force $root/export/component_tutorial.xsa
open_run impl_1
report_utilization -file $root/export/utilization.txt
report_timing_summary -file $root/export/timing.txt
puts "BUILD OK"
