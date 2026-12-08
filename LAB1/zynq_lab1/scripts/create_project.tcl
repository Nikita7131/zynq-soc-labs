# Lab 1 on Smart ZYNQ SP (xc7z020clg484-2): Nios II system from the DE1-SoC
# tutorial rebuilt with MicroBlaze in Vivado IP Integrator.
#   Platform Designer      -> IP Integrator block design "mb_system"
#   Nios II/e              -> MicroBlaze (no caches, no barrel shifter, HW multiplier on for mul)
#   on-chip memory 4 KB    -> LMB BRAM 8 KB at 0x00000000 (reset vector 0x0)
#   PIO switches / LEDs    -> AXI GPIO "switches" (8 in) / "leds" (8 out)
#   JTAG UART + JTAG Debug -> MDM (Debug & UART)
# Run from the project root:  vivado -mode batch -source scripts/create_project.tcl
set root [file normalize [file dirname [info script]]/..]
set part xc7z020clg484-2

create_project lights $root/vivado -part $part -force
set_property target_language Verilog [current_project]

create_bd_design mb_system

create_bd_port -dir I -type clk -freq_hz 50000000 clk_50
create_bd_port -dir I -type rst reset_n
set_property CONFIG.POLARITY ACTIVE_LOW [get_bd_ports reset_n]
create_bd_port -dir I -from 7 -to 0 switches
create_bd_port -dir O -from 7 -to 0 leds

set mb [create_bd_cell -type ip -vlnv xilinx.com:ip:microblaze microblaze_0]
apply_bd_automation -rule xilinx.com:bd_rule:microblaze -config {
  axi_intc {0} axi_periph {Enabled} cache {None} clk {/clk_50 (50 MHz)}
  debug_module {Debug & UART} ecc {None} local_mem {8KB} preset {None}
} $mb
set_property -dict [list CONFIG.C_USE_HW_MUL {1} CONFIG.C_USE_BARREL {0} \
                         CONFIG.C_USE_DIV {0}] $mb

# Reset from the board key (active low), like KEY[0] -> reset_n on DE1-SoC
set rst [get_bd_cells -filter {VLNV =~ "*proc_sys_reset*"}]
connect_bd_net [get_bd_ports reset_n] [get_bd_pins $rst/ext_reset_in]

set sw [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio switches]
set_property -dict [list CONFIG.C_GPIO_WIDTH {8} CONFIG.C_ALL_INPUTS {1}] $sw
set ld [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio leds]
set_property -dict [list CONFIG.C_GPIO_WIDTH {8} CONFIG.C_ALL_OUTPUTS {1}] $ld

foreach s {switches leds} {
  apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list \
    Clk_master {Auto} Clk_slave {Auto} Clk_xbar {Auto} \
    Master {/microblaze_0 (Periph)} Slave /$s/S_AXI ddr_seg {Auto} \
    intc_ip {New AXI Interconnect} master_apm {0}] [get_bd_intf_pins $s/S_AXI]
}
connect_bd_net [get_bd_ports switches] [get_bd_pins switches/gpio_io_i]
connect_bd_net [get_bd_ports leds]     [get_bd_pins leds/gpio_io_o]

# Fixed base addresses (the programs use them)
assign_bd_address
set_property offset 0x40020000 [get_bd_addr_segs microblaze_0/Data/SEG_leds_Reg]
set_property offset 0x40010000 [get_bd_addr_segs microblaze_0/Data/SEG_switches_Reg]
set_property offset 0x40000000 [get_bd_addr_segs microblaze_0/Data/SEG_leds_Reg]

regenerate_bd_layout
if {[info exists ::env(BD_ONLY)]} { puts "CELLS: [get_bd_cells]"; foreach p [get_bd_intf_pins -of [get_bd_cells] -filter {MODE==Slave && VLNV=~*aximm*}] { puts "$p <- [get_bd_intf_nets -quiet -of $p]" }; puts [join [get_bd_addr_segs -of [get_bd_addr_spaces microblaze_0/Data]] \n]; puts [get_bd_pins -of [get_bd_nets -of [get_bd_ports reset_n]]]; validate_bd_design; exit }
validate_bd_design
save_bd_design

# Address map for the report / software
set f [open $root/address_map.txt w]
foreach seg [get_bd_addr_segs -of_objects [get_bd_addr_spaces microblaze_0/Data]] {
  puts $f [format "%-40s 0x%08X  %s" [get_property NAME $seg] \
    [get_property OFFSET $seg] [get_property RANGE $seg]]
}
close $f

set bd [get_files mb_system.bd]
generate_target all $bd
make_wrapper -files $bd -top
add_files -norecurse [glob $root/vivado/lights.gen/sources_1/bd/mb_system/hdl/mb_system_wrapper.v]
add_files -norecurse $root/src/lights.v
add_files -fileset constrs_1 -norecurse $root/constraints/smart_zynq_sp_lab1.xdc
set_property top lights [current_fileset]
update_compile_order -fileset sources_1

launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "impl_1 failed" }

file mkdir $root/export
file copy -force $root/vivado/lights.runs/impl_1/lights.bit $root/export/lights.bit
write_hw_platform -fixed -include_bit -force $root/export/lights.xsa
open_run impl_1
report_utilization -file $root/export/utilization.txt
report_timing_summary -file $root/export/timing.txt
puts "BUILD OK"
