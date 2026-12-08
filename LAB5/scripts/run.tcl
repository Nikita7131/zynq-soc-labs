# xsdb scripts/run.tcl ELF [-nocon] : Actions -> Load (+ Continue): load the program into DDR
# on ARM core 0, PC = _start; with -nocon the core stays halted for single stepping
set elf [file normalize [lindex $argv 0]]
connect
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
catch {stop}
dow $elf
puts "loaded $elf, [rrd pc]"
if {"-nocon" ni $argv} { con; puts "running" }
