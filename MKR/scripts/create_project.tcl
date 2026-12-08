# MKR on Smart ZYNQ SP: system on chip with MicroBlaze that multiplies two
# 8-bit numbers received over UART ("$1,x,y;"), shows x and y on the LEDs in
# turn, the product on the 7-segment display and sends "$1=product;" back.
#   microblaze_0  MicroBlaze, 32 KB LMB BRAM, HW multiplier, MDM (debug)
#   uart          AXI UART Lite 115200 8N1 -> USB-UART of the board (FT2232 ch. B)
#   leds          AXI GPIO, 8 outputs
#   hex           AXI GPIO, 32 outputs: HEX3..HEX0 segments -> TM1637 module (HW-069)
#   timer         AXI Timer, free-running 50 MHz counter (LED toggling, scrolling)
# Run from the project root:  vivado -mode batch -source scripts/create_project.tcl
set root [file normalize [file dirname [info script]]/..]

create_project mkr $root/vivado -part xc7z020clg484-2 -force
set_property target_language Verilog [current_project]
create_bd_design mkr_system

create_bd_port -dir I -type clk -freq_hz 50000000 clk_50
create_bd_port -dir I -type rst reset_n
set_property CONFIG.POLARITY ACTIVE_LOW [get_bd_ports reset_n]

set mb [create_bd_cell -type ip -vlnv xilinx.com:ip:microblaze microblaze_0]
apply_bd_automation -rule xilinx.com:bd_rule:microblaze -config {
  axi_intc {0} axi_periph {Enabled} cache {None} clk {/clk_50 (50 MHz)}
  debug_module {Debug Only} ecc {None} local_mem {32KB} preset {None}
} $mb
set_property -dict [list CONFIG.C_USE_HW_MUL {1} CONFIG.C_USE_BARREL {1} CONFIG.C_USE_DIV {1}] $mb
set rst [get_bd_cells -filter {VLNV =~ "*proc_sys_reset*"}]
connect_bd_net [get_bd_ports reset_n] [get_bd_pins $rst/ext_reset_in]

set uart [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_uartlite uart]
set_property -dict [list CONFIG.C_BAUDRATE {115200} CONFIG.C_DATA_BITS {8} CONFIG.C_USE_PARITY {0}] $uart
set leds [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio leds]
set_property -dict [list CONFIG.C_GPIO_WIDTH {8} CONFIG.C_ALL_OUTPUTS {1}] $leds
set hex [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio hex]
set_property -dict [list CONFIG.C_GPIO_WIDTH {32} CONFIG.C_ALL_OUTPUTS {1}] $hex
set tmr [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_timer timer]

foreach s {uart/S_AXI leds/S_AXI hex/S_AXI timer/S_AXI} {
  apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list \
    Clk_master {Auto} Clk_slave {Auto} Clk_xbar {Auto} \
    Master {/microblaze_0 (Periph)} Slave /$s ddr_seg {Auto} \
    intc_ip {New AXI Interconnect} master_apm {0}] [get_bd_intf_pins $s]
}
make_bd_intf_pins_external [get_bd_intf_pins uart/UART]
set_property name UART [get_bd_intf_ports UART_0]
create_bd_port -dir O -from 7 -to 0 leds
connect_bd_net [get_bd_ports leds] [get_bd_pins leds/gpio_io_o]
create_bd_port -dir O -from 31 -to 0 hex
connect_bd_net [get_bd_ports hex] [get_bd_pins hex/gpio_io_o]

# fixed addresses for the program (sw/mkr/mkr.c)
assign_bd_address
set M microblaze_0/Data
foreach {seg off} {SEG_uart_Reg 0x40600000 SEG_leds_Reg 0x40000000 SEG_hex_Reg 0x40010000 SEG_timer_Reg 0x41C00000} {
  set_property offset $off [get_bd_addr_segs $M/$seg]
}

regenerate_bd_layout
validate_bd_design
save_bd_design

set f [open $root/address_map.txt w]
foreach s [get_bd_addr_segs -of [get_bd_addr_spaces $M]] {
  puts $f [format "%-36s 0x%08X  %s" [get_property NAME $s] [get_property OFFSET $s] [get_property RANGE $s]]
}
close $f
puts "ADDRESS MAP:\n[exec cat $root/address_map.txt]"
if {[info exists ::env(BD_ONLY)]} { exit }

set bd [get_files mkr_system.bd]
generate_target all $bd
make_wrapper -files $bd -top
add_files -norecurse $root/vivado/mkr.gen/sources_1/bd/mkr_system/hdl/mkr_system_wrapper.v
add_files -norecurse [list $root/src/mkr_top.v $root/src/tm1637.v]
add_files -fileset constrs_1 -norecurse $root/constraints/smart_zynq_sp_mkr.xdc
set_property top mkr_top [current_fileset]
update_compile_order -fileset sources_1

launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "impl_1 failed" }
file mkdir $root/export
file copy -force $root/vivado/mkr.runs/impl_1/mkr_top.bit $root/export/mkr.bit
write_hw_platform -fixed -include_bit -force $root/export/mkr.xsa
open_run impl_1
report_utilization -file $root/export/utilization.txt
report_timing_summary -file $root/export/timing.txt
puts "BUILD OK"
