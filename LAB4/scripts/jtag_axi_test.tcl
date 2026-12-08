# vivado -mode batch -source scripts/jtag_axi_test.tcl : transactions through JTAG_to_HPS_Bridge
# (JTAG to AXI Master -> S_AXI_GP0 (FPGA-to-HPS) -> PS interconnect -> M_AXI_GP0 -> FPGA ports / DDR)
set root [file normalize [file dirname [info script]]/..]
open_hw_manager
connect_hw_server -url localhost:3121
open_hw_target
set dev [lindex [get_hw_devices xc7z020*] 0]
current_hw_device $dev
set_property PROBES.FILE $root/export/comp_arm.ltx $dev
refresh_hw_device $dev
set axi [lindex [get_hw_axis] 0]
reset_hw_axi $axi
proc rd {axi addr} {
  set t [create_hw_axi_txn -force rd $axi -address $addr -type read -len 1]
  run_hw_axi -quiet $t
  return [get_property DATA $t]
}
proc wr {axi addr data} {
  set t [create_hw_axi_txn -force wr $axi -address $addr -type write -len 1 -data $data]
  run_hw_axi -quiet $t
}
puts "JTAG-AXI: SysID  (0x41230000) = 0x[rd $axi 41230000]"
puts "JTAG-AXI: build  (0x41230008) = 0x[rd $axi 41230008]"
wr $axi 41200000 000000A5
puts "JTAG-AXI: LEDs   (0x41200000) = 0x[rd $axi 41200000]  (wrote A5)"
puts "JTAG-AXI: DDR    (0x00100000) = 0x[rd $axi 00100000]  (first word of the loaded program)"
