# xsdb scripts/fpga.tcl [3|4] : program the FPGA (3 = tutorial HEX0..HEX2, 4 = task 1, default 4)
# and stop the MicroBlaze (no program, like "Program type = No Program" in Monitor Program)
set root [file normalize [file dirname [info script]]/..]
set digits [expr {[llength $argv] ? [lindex $argv 0] : 4}]
connect
catch { jtag targets -set -filter {name =~ "*SMT2*" || name =~ "*Digilent*"}; jtag frequency 2000000 }
targets -set -filter {name =~ "xc7z020*"}
fpga -file $root/export/component_tutorial_${digits}digits.bit
after 500
targets -set -filter {name =~ "MicroBlaze*#0"}
catch {stop}
puts "FPGA programmed: ${digits} digits"
