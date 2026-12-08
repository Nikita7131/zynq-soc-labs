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
fpga -file $root/export/audio_system.bit
targets -set -nocase -filter {name =~ "APU*"}
source $root/export/hw/ps7_init.tcl
ps7_init
ps7_post_config
memmap -addr 0x43C00000 -size 0x10000 -flags 3   ;# let xsdb access the parallel ports in the PL
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
catch {stop}
puts [format "System downloaded: ID of the parallel ports = 0x%08X (expect 0xDE10C0DE)" [mrd -value 0x43C00070]]
