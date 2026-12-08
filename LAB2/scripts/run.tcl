# xsdb scripts/run.tcl ELF : load and start a program (FPGA already programmed by fpga.tcl)
#   xsdb scripts/run.tcl sw/switches_display/switches_display.elf
set elf [file normalize [lindex $argv 0]]
connect
targets -set -filter {name =~ "MicroBlaze*#0"}
catch {stop}
rst -processor
dow $elf
con
puts "running $elf"
