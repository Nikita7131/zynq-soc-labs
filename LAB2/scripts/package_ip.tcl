# Package reg32_axi_interface + reg32 as a Vivado IP ("reg32_component") -
# the counterpart of Component Editor in Platform Designer (tutorial steps 5-13).
#   GUI: Tools -> Create and Package New IP -> Package a specified directory.
# IP Packager infers from the port names:
#   s_axi_*        -> S_AXI   AXI4-Lite slave   (Avalon-MM slave avalon_slave_0)
#   s_axi_aclk     -> clock   with ASSOCIATED_BUSIF S_AXI   (clock_sink)
#   s_axi_aresetn  -> reset   active low                    (clock_reset)
#   Q_export       -> plain port, exported in the block design (conduit_end)
# Run from the project root:  vivado -mode batch -source scripts/package_ip.tcl
set root  [file normalize [file dirname [info script]]/..]
set ipdir $root/ip_repo/reg32_component

file delete -force $ipdir
file mkdir $ipdir/hdl
foreach f {reg32.v reg32_axi_interface.v} { file copy $root/ip_src/$f $ipdir/hdl/$f }

create_project reg32_pkg $root/ip_build -part xc7z020clg484-2 -force
add_files [glob $ipdir/hdl/*.v]
set_property top reg32_axi_interface [current_fileset]
update_compile_order -fileset sources_1

ipx::package_project -root_dir $ipdir -vendor kpi.ua -library user -taxonomy /UserIP
set core [ipx::current_core]
set_property display_name {reg32_component} $core
set_property description {32-bit register with byte enables on AXI4-Lite (Lab 2)} $core
set_property version 1.0 $core
set_property core_revision 1 $core
set_property supported_families {zynq Production} $core

# The AXI-MM slave interface found from the s_axi_* ports (named s_axi or S_AXI)
set axi [lindex [ipx::get_bus_interfaces -of_objects $core \
  -filter {ABSTRACTION_TYPE_VLNV =~ "*aximm_rtl*"}] 0]
set axi_name [get_property name $axi]
# A slave needs a memory map for address assignment
set mm [ipx::get_memory_maps $axi_name -of_objects $core]
if {$mm eq ""} {
  set mm [ipx::add_memory_map $axi_name $core]
  set_property slave_memory_map_ref $axi_name $axi
}
if {[llength [ipx::get_address_blocks -of_objects $mm]] == 0} {
  ipx::add_address_block reg0 $mm
}
set_property range 4096 [lindex [ipx::get_address_blocks -of_objects $mm] 0]

puts "BUS INTERFACES: [ipx::get_bus_interfaces -of_objects $core]"
foreach b [ipx::get_bus_interfaces -of_objects $core] {
  puts "  $b : [get_property abstraction_type_vlnv $b]  [get_property interface_mode $b]"
}
puts "PORTS: [ipx::get_ports -of_objects $core]"

ipx::create_xgui_files $core
ipx::update_checksums $core
ipx::check_integrity $core
ipx::save_core $core
puts "IP PACKAGED: $ipdir"
close_project
