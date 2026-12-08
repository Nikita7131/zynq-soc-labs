# xsdb scripts/watch.tcl [seconds] : print the parallel ports when they change
# (read through the APU while the program runs)
set secs [expr {[llength $argv] ? [lindex $argv 0] : 30}]
connect
targets -set -nocase -filter {name =~ "APU*"}
memmap -addr 0x43C00000 -size 0x10000 -flags 3   ;# let xsdb access the parallel ports in the PL
set last ""
set t0 [clock milliseconds]
while {[clock milliseconds] - $t0 < $secs * 1000} {
  set v [mrd -value 0x43C00000 32]
  set now [format "LEDR=%02X HEX3_0=%08X SW=%02X KEY=%X" [lindex $v 0] [lindex $v 8] [lindex $v 16] [lindex $v 20]]
  if {$now ne $last} { puts [format "%7.3f s  %s" [expr {([clock milliseconds] - $t0) / 1000.0}] $now]; set last $now }
  after 20
}
