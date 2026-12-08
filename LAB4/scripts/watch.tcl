# xsdb scripts/watch.tcl [seconds] : print LEDs, HEX and the switches when they change
set secs [expr {[llength $argv] ? [lindex $argv 0] : 30}]
connect
targets -set -nocase -filter {name =~ "APU*"}
memmap -addr 0x41200000 -size 0x40000 -flags 3
set last ""
set t0 [clock milliseconds]
while {[clock milliseconds] - $t0 < $secs * 1000} {
  set now [format "LEDR=%02X HEX3_0=%08X SW=%02X" [mrd -value 0x41200000] [mrd -value 0x41210000] [mrd -value 0x41220000]]
  if {$now ne $last} { puts [format "%7.3f s  %s" [expr {([clock milliseconds] - $t0) / 1000.0}] $now]; set last $now }
  after 20
}
