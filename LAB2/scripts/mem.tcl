# xsdb scripts/mem.tcl ADDR [VALUE [b|h|w]] : the "Memory" tab of Monitor Program
#   xsdb scripts/mem.tcl 0x44A00000 0x1234579d      write a word, read it back
#   xsdb scripts/mem.tcl 0x44A00001 0xAB b          write one byte (byteenable / WSTRB = 0010)
#   xsdb scripts/mem.tcl 0x44A00000                 read
# The processor is stopped first: memory goes through its debug port.
set addr [lindex $argv 0]
connect
targets -set -filter {name =~ "MicroBlaze*#0"}
catch {stop}
if {[llength $argv] > 1} {
  set size [expr {[llength $argv] > 2 ? [lindex $argv 2] : "w"}]
  mwr -size $size $addr [lindex $argv 1]
  puts [format "write %s -> %s (size %s)" [lindex $argv 1] $addr $size]
}
set a [expr {$addr & ~3}]
puts [format "read  0x%08X = 0x%08X" $a [lindex [mrd -value $a] 0]]
