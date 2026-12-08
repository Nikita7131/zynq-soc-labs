# Smart ZYNQ SP, Lab 4 (analog of comp_arm.qsf)
set_property -dict {PACKAGE_PIN M19 IOSTANDARD LVCMOS33} [get_ports CLOCK_50]
create_clock -period 20.000 -name CLOCK_50 [get_ports CLOCK_50]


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

# butt1..butt8 (switches SW0..SW7)
set_property -dict {PACKAGE_PIN H20 IOSTANDARD LVCMOS33} [get_ports {SW[0]}]
set_property -dict {PACKAGE_PIN F18 IOSTANDARD LVCMOS33} [get_ports {SW[1]}]
set_property -dict {PACKAGE_PIN G17 IOSTANDARD LVCMOS33} [get_ports {SW[2]}]
set_property -dict {PACKAGE_PIN C18 IOSTANDARD LVCMOS33} [get_ports {SW[3]}]
set_property -dict {PACKAGE_PIN F19 IOSTANDARD LVCMOS33} [get_ports {SW[4]}]
set_property -dict {PACKAGE_PIN E19 IOSTANDARD LVCMOS33} [get_ports {SW[5]}]
set_property -dict {PACKAGE_PIN C22 IOSTANDARD LVCMOS33} [get_ports {SW[6]}]
set_property -dict {PACKAGE_PIN B21 IOSTANDARD LVCMOS33} [get_ports {SW[7]}]
set_property PULLUP true [get_ports {SW[*]}]

# Slow asynchronous I/O
set_false_path -from [get_ports {SW[*]}]
set_false_path -to [get_ports {LEDR[*]}]
set_false_path -to [get_ports {TM_CLK TM_DIO}]
set_false_path -from [get_ports {TM_CLK TM_DIO}]

set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

# UART0 (EMIO) <-> USB-UART
set_property -dict {PACKAGE_PIN M17 IOSTANDARD LVCMOS33} [get_ports UART_rxd]
set_property -dict {PACKAGE_PIN L17 IOSTANDARD LVCMOS33} [get_ports UART_txd]
