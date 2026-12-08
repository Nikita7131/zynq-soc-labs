# xsdb scripts/mem.tcl ADDR [VALUE] : Memory tab - read (or write, then read) a word
# through the APU (the system bus), the core keeps running
set addr [lindex $argv 0]
connect
targets -set -nocase -filter {name =~ "APU*"}
memmap -addr 0x43C00000 -size 0x10000 -flags 3   ;# let xsdb access the parallel ports in the PL
if {[llength $argv] > 1} { mwr $addr [lindex $argv 1] }
puts [format "0x%08X = 0x%08X" $addr [lindex [mrd -value $addr] 0]]
