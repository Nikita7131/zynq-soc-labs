# Lab 4 on Smart ZYNQ SP: own ARM system "Computer_System" built step by step
# (the counterpart of building Computer_System with the HPS in Qsys).
#   ArriaV/CycloneV Hard Processor System -> ZYNQ7 Processing System, configured here:
#       FPGA interfaces (bridges), peripheral pins (MIO), clocks, DDR3
#   System and SDRAM Clocks (PLL 50 -> 100 MHz) -> Clocking Wizard System_PLL
#   LWH2F bridge  -> M_AXI_GP0: LEDs, HEX, Slider_Switches, SysID
#   H2F bridge    -> M_AXI_GP1: Onchip_SRAM 256 KB
#   F2H bridge    -> S_AXI_GP0: JTAG_to_HPS_Bridge (JTAG to AXI Master) reaches the PS
# Run from the project root:  vivado -mode batch -source scripts/create_project.tcl
set root [file normalize [file dirname [info script]]/..]

create_project comp_arm $root/vivado -part xc7z020clg484-2 -force
set_property target_language Verilog [current_project]
add_files -norecurse [list $root/src/tm1637.v $root/src/comp_arm.v]

create_bd_design Computer_System

# ---------------------------------------------------------------- ARM processor (PS7)
set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7 ARM_A9_HPS]
set_property -dict [list \
  CONFIG.PCW_PRESET_BANK0_VOLTAGE {LVCMOS 3.3V} \
  CONFIG.PCW_PRESET_BANK1_VOLTAGE {LVCMOS 3.3V} \
  CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {33.333333} \
  CONFIG.PCW_APU_PERIPHERAL_FREQMHZ {666.666666} \
  CONFIG.PCW_UIPARAM_DDR_MEMORY_TYPE {DDR 3} \
  CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41K256M16 RE-125} \
  CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH {16 Bit} \
  CONFIG.PCW_SD0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_SD0_SD0_IO {MIO 40 .. 45} \
  CONFIG.PCW_USB0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_USB0_USB0_IO {MIO 28 .. 39} \
  CONFIG.PCW_USB_RESET_ENABLE {1} \
  CONFIG.PCW_USB0_RESET_ENABLE {1} \
  CONFIG.PCW_USB0_RESET_IO {MIO 46} \
  CONFIG.PCW_I2C_RESET_ENABLE {0} \
  CONFIG.PCW_UART0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_UART0_UART0_IO {EMIO} \
  CONFIG.PCW_GPIO_MIO_GPIO_ENABLE {1} \
  CONFIG.PCW_TTC0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_USE_M_AXI_GP0 {1} \
  CONFIG.PCW_USE_M_AXI_GP1 {1} \
  CONFIG.PCW_USE_S_AXI_GP0 {1} \
  CONFIG.PCW_EN_CLK0_PORT {1} \
  CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100} \
] $ps
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
  -config {make_external "FIXED_IO, DDR" apply_board_preset "0" Master "Disable" Slave "Disable"} $ps
# UART0 on EMIO -> the board's USB-UART (FT2232 channel B)
make_bd_intf_pins_external [get_bd_intf_pins $ps/UART_0]
set_property name UART_0 [get_bd_intf_ports UART_0_0]

# ---------------------------------------------------------------- System PLL
create_bd_port -dir I -type clk -freq_hz 50000000 system_pll_ref_clk
set pll [create_bd_cell -type ip -vlnv xilinx.com:ip:clk_wiz System_PLL]
set_property -dict [list CONFIG.PRIM_IN_FREQ {50.000} CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {100.000} \
  CONFIG.USE_RESET {false} CONFIG.CLK_OUT1_PORT {sys_clk}] $pll
connect_bd_net [get_bd_ports system_pll_ref_clk] [get_bd_pins $pll/clk_in1]
set rst [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset System_PLL_reset]
connect_bd_net [get_bd_pins $pll/sys_clk] [get_bd_pins $rst/slowest_sync_clk]
connect_bd_net [get_bd_pins $pll/locked] [get_bd_pins $rst/dcm_locked]
connect_bd_net [get_bd_pins $ps/FCLK_RESET0_N] [get_bd_pins $rst/ext_reset_in]
foreach p {M_AXI_GP0_ACLK M_AXI_GP1_ACLK S_AXI_GP0_ACLK} {
  connect_bd_net [get_bd_pins $pll/sys_clk] [get_bd_pins $ps/$p]
}
create_bd_port -dir O -type clk sys_clk
connect_bd_net [get_bd_ports sys_clk] [get_bd_pins $pll/sys_clk]

# ---------------------------------------------------------------- FPGA components
set sw  [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio Slider_Switches]
set_property -dict [list CONFIG.C_GPIO_WIDTH {8} CONFIG.C_ALL_INPUTS {1}] $sw
set led [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio LEDs]
set_property -dict [list CONFIG.C_GPIO_WIDTH {8} CONFIG.C_ALL_OUTPUTS {1}] $led
set hex [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio HEX3_HEX0]
set_property -dict [list CONFIG.C_GPIO_WIDTH {32} CONFIG.C_ALL_OUTPUTS {1}] $hex
# System ID: channel 1 = ID, channel 2 = build time (like the Qsys System ID Peripheral)
set sid [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio SysID]
set_property -dict [list CONFIG.C_GPIO_WIDTH {32} CONFIG.C_ALL_INPUTS {1} \
  CONFIG.C_IS_DUAL {1} CONFIG.C_GPIO2_WIDTH {32} CONFIG.C_ALL_INPUTS_2 {1}] $sid
set id_c [create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant SysID_id]
set_property -dict [list CONFIG.CONST_WIDTH {32} CONFIG.CONST_VAL {0x4C414234}] $id_c   ;# "LAB4"
set ts_c [create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant SysID_timestamp]
set_property -dict [list CONFIG.CONST_WIDTH {32} CONFIG.CONST_VAL [format 0x%08X [clock seconds]]] $ts_c
connect_bd_net [get_bd_pins $id_c/dout] [get_bd_pins $sid/gpio_io_i]
connect_bd_net [get_bd_pins $ts_c/dout] [get_bd_pins $sid/gpio2_io_i]

set sram_ctl [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl Onchip_SRAM]
set_property CONFIG.SINGLE_PORT_BRAM {1} $sram_ctl

set jtag [create_bd_cell -type ip -vlnv xilinx.com:ip:jtag_axi JTAG_to_HPS_Bridge]
set_property CONFIG.PROTOCOL {2} $jtag     ;# AXI4-Lite

# ---------------------------------------------------------------- connections (bridges)
proc axi_link {master slave} {
  apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list \
    Clk_master {/System_PLL/sys_clk (100 MHz)} Clk_slave {/System_PLL/sys_clk (100 MHz)} \
    Clk_xbar {/System_PLL/sys_clk (100 MHz)} Master $master Slave $slave \
    ddr_seg {Auto} intc_ip {New AXI SmartConnect} master_apm {0}] [get_bd_intf_pins [string range $slave 1 end]]
}
foreach s {/LEDs/S_AXI /HEX3_HEX0/S_AXI /Slider_Switches/S_AXI /SysID/S_AXI} {
  axi_link /ARM_A9_HPS/M_AXI_GP0 $s                  ;# lightweight HPS-to-FPGA
}
axi_link /ARM_A9_HPS/M_AXI_GP1 /Onchip_SRAM/S_AXI    ;# HPS-to-FPGA
axi_link /JTAG_to_HPS_Bridge/M_AXI /ARM_A9_HPS/S_AXI_GP0   ;# FPGA-to-HPS
apply_bd_automation -rule xilinx.com:bd_rule:bram_cntlr -config {BRAM "Auto"} [get_bd_intf_pins Onchip_SRAM/BRAM_PORTA]

# exported signals (the Export column)
create_bd_port -dir I -from 7 -to 0 slider_switches
connect_bd_net [get_bd_ports slider_switches] [get_bd_pins $sw/gpio_io_i]
create_bd_port -dir O -from 7 -to 0 leds
connect_bd_net [get_bd_ports leds] [get_bd_pins $led/gpio_io_o]
create_bd_port -dir O -from 31 -to 0 hex3_hex0
connect_bd_net [get_bd_ports hex3_hex0] [get_bd_pins $hex/gpio_io_o]

# ---------------------------------------------------------------- base addresses
assign_bd_address
proc seg_of {space pat} { return [get_bd_addr_segs -of [get_bd_addr_spaces $space] -filter "NAME =~ *$pat*"] }
set M ARM_A9_HPS/Data
foreach {pat off rng} {LEDs 0x41200000 64K HEX3_HEX0 0x41210000 64K
                       Slider_Switches 0x41220000 64K SysID 0x41230000 64K} {
  set s [seg_of $M $pat]; set_property range $rng $s; set_property offset $off $s
}
set s [seg_of $M Onchip_SRAM]; set_property range 256K $s; set_property offset 0x80000000 $s

regenerate_bd_layout
validate_bd_design
save_bd_design

set f [open $root/address_map.txt w]
foreach sp [get_bd_addr_spaces -of [get_bd_cells {ARM_A9_HPS JTAG_to_HPS_Bridge}]] {
  foreach s [get_bd_addr_segs -of $sp] {
    if {[get_property OFFSET $s] eq ""} continue      ;# excluded / not assigned
    puts $f [format "%-28s %-48s 0x%08X  %s" [get_property NAME $sp] [get_property NAME $s] \
      [get_property OFFSET $s] [get_property RANGE $s]]
  }
}
close $f
puts "ADDRESS MAP:\n[exec cat $root/address_map.txt]"
if {[info exists ::env(BD_ONLY)]} { exit }

set bd [get_files Computer_System.bd]
generate_target all $bd
make_wrapper -files $bd -top
add_files -norecurse $root/vivado/comp_arm.gen/sources_1/bd/Computer_System/hdl/Computer_System_wrapper.v
add_files -fileset constrs_1 -norecurse $root/constraints/smart_zynq_sp_lab4.xdc
set_property top comp_arm [current_fileset]
update_compile_order -fileset sources_1

launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "impl_1 failed" }

file mkdir $root/export/hw
file copy -force $root/vivado/comp_arm.runs/impl_1/comp_arm.bit $root/export/comp_arm.bit
catch {file copy -force {*}[glob $root/vivado/comp_arm.runs/impl_1/*.ltx] $root/export/}
write_hw_platform -fixed -include_bit -force $root/export/comp_arm.xsa
exec unzip -o $root/export/comp_arm.xsa ps7_init.tcl ps7_init.c ps7_init.h -d $root/export/hw
open_run impl_1
report_utilization -file $root/export/utilization.txt
report_timing_summary -file $root/export/timing.txt
puts "BUILD OK"
