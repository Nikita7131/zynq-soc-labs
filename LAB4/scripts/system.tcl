# xsdb scripts/system.tcl : "Download System" of Monitor Program -
# reset the Zynq, program the FPGA with the Computer, run the "preloader"
# (ps7_init: clocks, DDR, MIO; ps7_post_config: opens the PS-PL level shifters)
set root [file normalize [file dirname [info script]]/..]
connect
catch { jtag targets -set -filter {name =~ "*SMT2*" || name =~ "*Digilent*"}; jtag frequency 2000000 }
targets -set -nocase -filter {name =~ "APU*"}
rst -system
after 1000
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
catch {stop}
targets -set -nocase -filter {name =~ "xc7z020*"}
fpga -file $root/export/comp_arm.bit
targets -set -nocase -filter {name =~ "APU*"}
source $root/export/hw/ps7_init.tcl
ps7_init
ps7_post_config
memmap -addr 0x41200000 -size 0x40000 -flags 3; memmap -addr 0x80000000 -size 0x40000 -flags 3   ;# FPGA components on LWH2F / H2F
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
catch {stop}
puts [format "System downloaded: SysID = 0x%08X (expect 0x4C414234), build time %s" [mrd -value 0x41230000] [clock format [mrd -value 0x41230008] -format "%Y-%m-%d %H:%M:%S"]]
