# Smart ZYNQ SP, MKR: MicroBlaze + UART + LEDs + TM1637
set_property -dict {PACKAGE_PIN M19 IOSTANDARD LVCMOS33} [get_ports CLOCK_50]
create_clock -period 20.000 -name CLOCK_50 [get_ports CLOCK_50]

# On-board key (active low) -> reset
set_property -dict {PACKAGE_PIN K21 IOSTANDARD LVCMOS33} [get_ports {KEY[0]}]

# TM1637 4-digit display (HW-069), open drain; power the module from 3.3 V
set_property -dict {PACKAGE_PIN B16 IOSTANDARD LVCMOS33 PULLUP true} [get_ports TM_CLK]
set_property -dict {PACKAGE_PIN B17 IOSTANDARD LVCMOS33 PULLUP true} [get_ports TM_DIO]

# led1..led8
set_property -dict {PACKAGE_PIN H19 IOSTANDARD LVCMOS33} [get_ports {LEDR[0]}]
set_property -dict {PACKAGE_PIN E18 IOSTANDARD LVCMOS33} [get_ports {LEDR[1]}]
set_property -dict {PACKAGE_PIN F17 IOSTANDARD LVCMOS33} [get_ports {LEDR[2]}]
set_property -dict {PACKAGE_PIN C17 IOSTANDARD LVCMOS33} [get_ports {LEDR[3]}]
set_property -dict {PACKAGE_PIN G19 IOSTANDARD LVCMOS33} [get_ports {LEDR[4]}]
set_property -dict {PACKAGE_PIN E20 IOSTANDARD LVCMOS33} [get_ports {LEDR[5]}]
set_property -dict {PACKAGE_PIN D22 IOSTANDARD LVCMOS33} [get_ports {LEDR[6]}]
set_property -dict {PACKAGE_PIN B22 IOSTANDARD LVCMOS33} [get_ports {LEDR[7]}]


# Slow asynchronous I/O
set_false_path -from [get_ports {KEY[*]}]
set_false_path -to [get_ports {LEDR[*]}]
set_false_path -to [get_ports {TM_CLK TM_DIO}]
set_false_path -from [get_ports {TM_CLK TM_DIO}]

set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

# AXI UART Lite <-> USB-UART (FT2232 channel B)
set_property -dict {PACKAGE_PIN M17 IOSTANDARD LVCMOS33} [get_ports UART_rxd]
set_property -dict {PACKAGE_PIN L17 IOSTANDARD LVCMOS33} [get_ports UART_txd]
set_false_path -from [get_ports UART_rxd]
set_false_path -to [get_ports UART_txd]
