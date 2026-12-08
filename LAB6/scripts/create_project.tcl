# Lab 6 on Smart ZYNQ SP: video system - the DE1-SoC Computer reduced to the parts
# the video program uses (Lab 6, part 1, steps 3-4):
#   HPS (ARM Cortex-A9, DDR3)       -> Zynq PS7 (ARM Cortex-A9 666.7 MHz, 512 MB DDR3)
#   LEDR / KEY parallel ports       -> de1_io_axi at 0x43C00000 (DE1 register offsets)
#   AV_Config + ADV7180 + camera    -> USB0 of the PS ("USB slave" connector): the board is a
#                                      USB CDC-ACM device, the PC sends the camera frames
#   Video_In_Subsystem, edge detection,
#   VGA_Subsystem + pixel buffer    -> video_sys (src/video_sys.v) at 0x43C80000:
#                                      video in, Sobel filter, 320x240 buffer, HDMI 640x480
#   JTAG UART                       -> UART0 (EMIO) -> USB-UART of the board
# Run from the project root:  vivado -mode batch -source scripts/create_project.tcl
set root [file normalize [file dirname [info script]]/..]

create_project video_system $root/vivado -part xc7z020clg484-2 -force
set_property target_language Verilog [current_project]
add_files -norecurse [list $root/src/de1_io_axi.v $root/src/tm1637.v $root/src/video_sys.v $root/src/dvi_tx.v $root/src/video_system.v]
update_compile_order -fileset sources_1

create_bd_design video_system_bd

set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7 processing_system7_0]
set_property -dict [list \
  CONFIG.PCW_PRESET_BANK0_VOLTAGE {LVCMOS 3.3V} \
  CONFIG.PCW_PRESET_BANK1_VOLTAGE {LVCMOS 3.3V} \
  CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {33.333333} \
  CONFIG.PCW_APU_PERIPHERAL_FREQMHZ {666.666666} \
  CONFIG.PCW_UIPARAM_DDR_MEMORY_TYPE {DDR 3} \
  CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41K256M16 RE-125} \
  CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH {16 Bit} \
  CONFIG.PCW_USB0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_USB0_USB0_IO {MIO 28 .. 39} \
  CONFIG.PCW_USB_RESET_ENABLE {1} \
  CONFIG.PCW_USB0_RESET_ENABLE {1} \
  CONFIG.PCW_USB0_RESET_IO {MIO 46} \
  CONFIG.PCW_I2C_RESET_ENABLE {0} \
  CONFIG.PCW_UART0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_UART0_UART0_IO {EMIO} \
  CONFIG.PCW_GPIO_MIO_GPIO_ENABLE {1} \
  CONFIG.PCW_USE_M_AXI_GP0 {1} \
  CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100} \
  CONFIG.PCW_USE_FABRIC_INTERRUPT {1} \
  CONFIG.PCW_IRQ_F2P_INTR {1} \
] $ps
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
  -config {make_external "FIXED_IO, DDR" apply_board_preset "0" Master "Disable" Slave "Disable"} $ps

# UART0 on EMIO -> the board's USB-UART (FT2232 channel B)
make_bd_intf_pins_external [get_bd_intf_pins $ps/UART_0]
set_property name UART_0 [get_bd_intf_ports UART_0_0]

# Parallel ports (LEDR, KEY; HEX shows the state of the program)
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

# Video part: video in, edge detection, pixel buffer, HDMI output
set vid [create_bd_cell -type module -reference video_sys video_sys_0]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 \
  -config {Clk_master {/processing_system7_0/FCLK_CLK0 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} \
           Master {/processing_system7_0/M_AXI_GP0} Slave {/video_sys_0/s_axi} intc_ip {/ps7_0_axi_periph} master_apm {0}} \
  [get_bd_intf_pins $vid/s_axi]
set vseg [get_bd_addr_segs -of [get_bd_addr_spaces processing_system7_0/Data] -filter {NAME =~ *video_sys_0*}]
set_property offset 0x43C80000 $vseg
set_property range 512K $vseg
create_bd_port -dir I -type clk -freq_hz 25000000 pix_clk
connect_bd_net [get_bd_ports pix_clk] [get_bd_pins $vid/pix_clk]
foreach {p w} {vid_r 8 vid_g 8 vid_b 8} {
  create_bd_port -dir O -from [expr {$w - 1}] -to 0 $p
  connect_bd_net [get_bd_ports $p] [get_bd_pins $vid/$p]
}
foreach p {vid_hs vid_vs vid_de} {
  create_bd_port -dir O $p
  connect_bd_net [get_bd_ports $p] [get_bd_pins $vid/$p]
}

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

set bd [get_files video_system_bd.bd]
generate_target all $bd
make_wrapper -files $bd -top
add_files -norecurse $root/vivado/video_system.gen/sources_1/bd/video_system_bd/hdl/video_system_bd_wrapper.v
add_files -fileset constrs_1 -norecurse $root/constraints/smart_zynq_sp_lab6.xdc
set_property top video_system [current_fileset]
update_compile_order -fileset sources_1

launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "impl_1 failed" }

file mkdir $root/export
file copy -force $root/vivado/video_system.runs/impl_1/video_system.bit $root/export/video_system.bit
write_hw_platform -fixed -include_bit -force $root/export/video_system.xsa
# ps7_init.tcl from the XSA: the "preloader" xsdb runs before a program is loaded
file mkdir $root/export/hw
exec unzip -o $root/export/video_system.xsa ps7_init.tcl ps7_init.c ps7_init.h -d $root/export/hw
open_run impl_1
report_utilization -file $root/export/utilization.txt
report_timing_summary -file $root/export/timing.txt
puts "BUILD OK"
