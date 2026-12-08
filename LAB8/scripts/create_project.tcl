# Smart ZYNQ SP (XC7Z020-CLG484) - base hardware for Linux
# Recreates "Petalinux chapter 1" from hellofpga.com:
#   DDR3 512MB, QSPI, SD0, USB0 (host), UART0 via EMIO, 4x EMIO GPIO,
#   ENET0 via EMIO -> GMII to RGMII -> RTL8211E
# Usage: vivado -mode batch -source scripts/create_project.tcl

set root [file normalize [file dirname [info script]]/..]
set proj_name lab8_linux
set proj_dir  $root/vivado
set part      xc7z020clg484-2

create_project $proj_name $proj_dir -part $part -force
set_property target_language Verilog [current_project]
# RTL used as a module reference inside the block design
add_files -norecurse [list $root/src/gmii_rx_fix.v $root/src/de1_io_axi.v]
update_compile_order -fileset sources_1

# ---------------------------------------------------------------- block design
create_bd_design ZYNQ_CORE

set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7 processing_system7_0]
set_property -dict [list \
  CONFIG.PCW_PRESET_BANK0_VOLTAGE {LVCMOS 3.3V} \
  CONFIG.PCW_PRESET_BANK1_VOLTAGE {LVCMOS 3.3V} \
  CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {33.333333} \
  CONFIG.PCW_UIPARAM_DDR_MEMORY_TYPE {DDR 3} \
  CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41K256M16 RE-125} \
  CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH {16 Bit} \
  CONFIG.PCW_QSPI_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_QSPI_GRP_SINGLE_SS_ENABLE {1} \
  CONFIG.PCW_QSPI_GRP_FBCLK_ENABLE {1} \
  CONFIG.PCW_SD0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_SD0_SD0_IO {MIO 40 .. 45} \
  CONFIG.PCW_ENET0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_ENET0_ENET0_IO {EMIO} \
  CONFIG.PCW_ENET0_GRP_MDIO_ENABLE {1} \
  CONFIG.PCW_ENET0_GRP_MDIO_IO {EMIO} \
  CONFIG.PCW_USB0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_USB0_USB0_IO {MIO 28 .. 39} \
  CONFIG.PCW_USB_RESET_ENABLE {1} \
  CONFIG.PCW_USB0_RESET_ENABLE {1} \
  CONFIG.PCW_USB0_RESET_IO {MIO 46} \
  CONFIG.PCW_I2C_RESET_ENABLE {0} \
  CONFIG.PCW_UART0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_UART0_UART0_IO {EMIO} \
  CONFIG.PCW_GPIO_MIO_GPIO_ENABLE {1} \
  CONFIG.PCW_GPIO_EMIO_GPIO_ENABLE {1} \
  CONFIG.PCW_GPIO_EMIO_GPIO_IO {4} \
  CONFIG.PCW_USE_M_AXI_GP0 {1} \
  CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {200} \
  CONFIG.PCW_EN_CLK1_PORT {1} \
  CONFIG.PCW_FPGA1_PERIPHERAL_FREQMHZ {100} \
  CONFIG.PCW_USE_FABRIC_INTERRUPT {1} \
  CONFIG.PCW_IRQ_F2P_INTR {1} \
] $ps

apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
  -config {make_external "FIXED_IO, DDR" apply_board_preset "0" Master "Disable" Slave "Disable"} $ps

# GMII (PS EMIO) -> RGMII (RTL8211E)
set g2r [create_bd_cell -type ip -vlnv xilinx.com:ip:gmii_to_rgmii gmii_to_rgmii_0]
set_property -dict [list \
  CONFIG.C_EXTERNAL_CLOCK {false} \
  CONFIG.C_USE_IDELAY_CTRL {true} \
  CONFIG.C_PHYADDR {8} \
  CONFIG.SupportLevel {Include_Shared_Logic_in_Core} \
] $g2r

# gmii_to_rgmii reset is active-high, FCLK_RESET0_N is active-low
set inv [create_bd_cell -type ip -vlnv xilinx.com:ip:util_vector_logic util_vector_logic_0]
set_property -dict [list CONFIG.C_OPERATION {not} CONFIG.C_SIZE {1}] $inv

# GMII PS <-> converter, pin by pin so RX goes through gmii_rx_fix
# (filters the RX_ER glitches the converter makes at 10/100, see src/gmii_rx_fix.v)
set fix [create_bd_cell -type module -reference gmii_rx_fix gmii_rx_fix_0]
connect_bd_net [get_bd_pins $g2r/gmii_rx_clk] [get_bd_pins $ps/ENET0_GMII_RX_CLK] [get_bd_pins $fix/gmii_rx_clk]
connect_bd_net [get_bd_pins $g2r/gmii_rxd]   [get_bd_pins $fix/in_rxd]
connect_bd_net [get_bd_pins $g2r/gmii_rx_dv] [get_bd_pins $fix/in_rx_dv]
connect_bd_net [get_bd_pins $g2r/gmii_rx_er] [get_bd_pins $fix/in_rx_er]
connect_bd_net [get_bd_pins $fix/out_rxd]   [get_bd_pins $ps/ENET0_GMII_RXD]
connect_bd_net [get_bd_pins $fix/out_rx_dv] [get_bd_pins $ps/ENET0_GMII_RX_DV]
connect_bd_net [get_bd_pins $fix/out_rx_er] [get_bd_pins $ps/ENET0_GMII_RX_ER]
connect_bd_net [get_bd_pins $g2r/gmii_tx_clk] [get_bd_pins $ps/ENET0_GMII_TX_CLK]
connect_bd_net [get_bd_pins $ps/ENET0_GMII_TXD]   [get_bd_pins $g2r/gmii_txd]
connect_bd_net [get_bd_pins $ps/ENET0_GMII_TX_EN] [get_bd_pins $g2r/gmii_tx_en]
connect_bd_net [get_bd_pins $ps/ENET0_GMII_TX_ER] [get_bd_pins $g2r/gmii_tx_er]
connect_bd_net [get_bd_pins $g2r/gmii_col] [get_bd_pins $ps/ENET0_GMII_COL]
connect_bd_net [get_bd_pins $g2r/gmii_crs] [get_bd_pins $ps/ENET0_GMII_CRS]
connect_bd_intf_net [get_bd_intf_pins $ps/MDIO_ETHERNET_0] [get_bd_intf_pins $g2r/MDIO_GEM]
connect_bd_net [get_bd_pins $ps/FCLK_CLK0] [get_bd_pins $g2r/clkin]
connect_bd_net [get_bd_pins $ps/FCLK_RESET0_N] [get_bd_pins $inv/Op1]
connect_bd_net [get_bd_pins $inv/Res] [get_bd_pins $g2r/tx_reset] [get_bd_pins $g2r/rx_reset]

# External interfaces (names match TopModule.v)
create_bd_intf_port -mode Master -vlnv xilinx.com:interface:rgmii_rtl:1.0 RGMII_0
connect_bd_intf_net [get_bd_intf_ports RGMII_0] [get_bd_intf_pins $g2r/RGMII]
create_bd_intf_port -mode Master -vlnv xilinx.com:interface:mdio_rtl:1.0 MDIO_PHY_0
connect_bd_intf_net [get_bd_intf_ports MDIO_PHY_0] [get_bd_intf_pins $g2r/MDIO_PHY]

# DE1-SoC-style I/O block (LEDR / HEX / KEY + IRQ) on M_AXI_GP0 at 0x43C00000.
# The LEDs/keys used to be EMIO GPIO; EMIO GPIO stays in the PS but is not pinned.
set de1 [create_bd_cell -type module -reference de1_io_axi de1_io_0]
connect_bd_net [get_bd_pins $ps/FCLK_CLK1] [get_bd_pins $ps/M_AXI_GP0_ACLK]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 \
  -config {Clk_master {/processing_system7_0/FCLK_CLK1 (100 MHz)} Clk_slave {Auto} Clk_xbar {Auto} \
           Master {/processing_system7_0/M_AXI_GP0} Slave {/de1_io_0/s_axi} intc_ip {New AXI Interconnect} master_apm {0}} \
  [get_bd_intf_pins de1_io_0/s_axi]
set_property offset 0x43C00000 [get_bd_addr_segs -of [get_bd_addr_spaces processing_system7_0/Data] -filter {NAME =~ *de1_io_0*}]
set_property range 64K [get_bd_addr_segs -of [get_bd_addr_spaces processing_system7_0/Data] -filter {NAME =~ *de1_io_0*}]
# IRQ_F2P[0] = KEY (GIC 61), IRQ_F2P[1] = FPGA Timer0 (GIC 62)
set cc [create_bd_cell -type ip -vlnv xilinx.com:ip:xlconcat irq_concat]
set_property CONFIG.NUM_PORTS {2} $cc
connect_bd_net [get_bd_pins $de1/irq] [get_bd_pins $cc/In0]
connect_bd_net [get_bd_pins $de1/irq_timer] [get_bd_pins $cc/In1]
connect_bd_net [get_bd_pins $cc/dout] [get_bd_pins $ps/IRQ_F2P]
create_bd_port -dir I -from 1 -to 0 key_n
connect_bd_net [get_bd_ports key_n] [get_bd_pins $de1/key_n]
create_bd_port -dir I -from 7 -to 0 sw
connect_bd_net [get_bd_ports sw] [get_bd_pins $de1/sw]
create_bd_port -dir O -from 9 -to 0 ledr
connect_bd_net [get_bd_ports ledr] [get_bd_pins $de1/ledr]
create_bd_port -dir O -from 47 -to 0 hex
connect_bd_net [get_bd_ports hex] [get_bd_pins $de1/hex]
create_bd_port -dir O -from 9 -to 0 key_state
connect_bd_net [get_bd_ports key_state] [get_bd_pins $de1/key_state]
create_bd_intf_port -mode Master -vlnv xilinx.com:interface:uart_rtl:1.0 UART_0_0
connect_bd_intf_net [get_bd_intf_ports UART_0_0] [get_bd_intf_pins $ps/UART_0]

regenerate_bd_layout
validate_bd_design
save_bd_design

set bd_file [get_files ZYNQ_CORE.bd]
generate_target all $bd_file
make_wrapper -files $bd_file -top
add_files -norecurse [file dirname $bd_file]/hdl/ZYNQ_CORE_wrapper.v

# ---------------------------------------------------------------- top + xdc
add_files -norecurse [list $root/src/TopModule.v $root/src/hdmi_panel.v $root/src/dvi_tx.v $root/src/tm1637.v]
add_files -fileset constrs_1 -norecurse $root/constraints/smart_zynq_sp.xdc
set_property top TopModule [current_fileset]
update_compile_order -fileset sources_1

# ---------------------------------------------------------------- build
launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
  error "Implementation failed"
}

file mkdir $root/export
write_hw_platform -fixed -include_bit -force $root/export/system.xsa
file copy -force $proj_dir/$proj_name.runs/impl_1/TopModule.bit $root/export/system.bit
puts "DONE: $root/export/system.xsa"
