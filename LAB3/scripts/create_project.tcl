# Lab 3 on Smart ZYNQ SP: "Smart ZYNQ SP Computer" - the counterpart of the
# DE1-SoC Computer that Monitor Program downloads for the ARM samples.
#   HPS (ARM Cortex-A9, DDR3)   -> Zynq PS7 (ARM Cortex-A9, 512 MB DDR3); PS settings
#                                  taken from the KPILABS base project of this board
#   lightweight HPS-to-FPGA bridge -> M_AXI_GP0
#   parallel ports LEDR/HEX/SW/KEY -> de1_io_axi at 0x43C00000 (DE1 register offsets)
#   KEY interrupt (GIC ID 73)   -> IRQ_F2P[0] (GIC ID 61)
# Run from the project root:  vivado -mode batch -source scripts/create_project.tcl
set root [file normalize [file dirname [info script]]/..]

create_project sz_computer $root/vivado -part xc7z020clg484-2 -force
set_property target_language Verilog [current_project]
add_files -norecurse [list $root/src/de1_io_axi.v $root/src/tm1637.v $root/src/sz_computer.v]
update_compile_order -fileset sources_1

create_bd_design sz_computer_bd

set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7 processing_system7_0]
set_property -dict [list \
  CONFIG.PCW_PRESET_BANK0_VOLTAGE {LVCMOS 3.3V} \
  CONFIG.PCW_PRESET_BANK1_VOLTAGE {LVCMOS 3.3V} \
  CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {33.333333} \
  CONFIG.PCW_UIPARAM_DDR_MEMORY_TYPE {DDR 3} \
  CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41K256M16 RE-125} \
  CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH {16 Bit} \
  CONFIG.PCW_USE_M_AXI_GP0 {1} \
  CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100} \
  CONFIG.PCW_USE_FABRIC_INTERRUPT {1} \
  CONFIG.PCW_IRQ_F2P_INTR {1} \
] $ps
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
  -config {make_external "FIXED_IO, DDR" apply_board_preset "0" Master "Disable" Slave "Disable"} $ps

# Parallel ports of the "Computer"
set de1 [create_bd_cell -type module -reference de1_io_axi de1_io_0]
connect_bd_net [get_bd_pins $ps/FCLK_CLK0] [get_bd_pins $ps/M_AXI_GP0_ACLK]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 \
  -config {Clk_master {/processing_system7_0/FCLK_CLK0 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} \
           Master {/processing_system7_0/M_AXI_GP0} Slave {/de1_io_0/s_axi} intc_ip {New AXI Interconnect} master_apm {0}} \
  [get_bd_intf_pins $de1/s_axi]
set seg [get_bd_addr_segs -of [get_bd_addr_spaces processing_system7_0/Data] -filter {NAME =~ *de1_io_0*}]
set_property offset 0x43C00000 $seg
set_property range 64K $seg
connect_bd_net [get_bd_pins $de1/irq] [get_bd_pins $ps/IRQ_F2P]

create_bd_port -dir O -type clk clk_100
connect_bd_net [get_bd_ports clk_100] [get_bd_pins $ps/FCLK_CLK0]
create_bd_port -dir I -from 1 -to 0 key_n
connect_bd_net [get_bd_ports key_n] [get_bd_pins $de1/key_n]
create_bd_port -dir I -from 7 -to 0 sw
connect_bd_net [get_bd_ports sw] [get_bd_pins $de1/sw]
create_bd_port -dir O -from 9 -to 0 ledr
connect_bd_net [get_bd_ports ledr] [get_bd_pins $de1/ledr]
create_bd_port -dir O -from 47 -to 0 hex
connect_bd_net [get_bd_ports hex] [get_bd_pins $de1/hex]

regenerate_bd_layout
validate_bd_design
save_bd_design

set f [open $root/address_map.txt w]
foreach s [get_bd_addr_segs -of_objects [get_bd_addr_spaces processing_system7_0/Data]] {
  puts $f [format "%-40s 0x%08X  %s" [get_property NAME $s] [get_property OFFSET $s] [get_property RANGE $s]]
}
close $f
puts "ADDRESS MAP:\n[exec cat $root/address_map.txt]"
if {[info exists ::env(BD_ONLY)]} { exit }

set bd [get_files sz_computer_bd.bd]
generate_target all $bd
make_wrapper -files $bd -top
add_files -norecurse $root/vivado/sz_computer.gen/sources_1/bd/sz_computer_bd/hdl/sz_computer_bd_wrapper.v
add_files -fileset constrs_1 -norecurse $root/constraints/smart_zynq_sp_lab3.xdc
set_property top sz_computer [current_fileset]
update_compile_order -fileset sources_1

launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "impl_1 failed" }

file mkdir $root/export
file copy -force $root/vivado/sz_computer.runs/impl_1/sz_computer.bit $root/export/sz_computer.bit
write_hw_platform -fixed -include_bit -force $root/export/sz_computer.xsa
# ps7_init.tcl from the XSA: the "preloader" xsdb runs before a program is loaded
file mkdir $root/export/hw
exec unzip -o $root/export/sz_computer.xsa ps7_init.tcl ps7_init.c ps7_init.h -d $root/export/hw
open_run impl_1
report_utilization -file $root/export/utilization.txt
report_timing_summary -file $root/export/timing.txt
puts "BUILD OK"
