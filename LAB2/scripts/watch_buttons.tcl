# xsdb scripts/watch_buttons.tcl [seconds]: print buttons (GPIO) and to_hex register changes (CPU keeps running)
set secs [expr {[llength $argv] ? [lindex $argv 0] : 60}]
connect
targets -set -filter {name =~ "MicroBlaze*#0"}
set last ""
set t0 [clock milliseconds]
while {[clock milliseconds] - $t0 < $secs * 1000} {
  set sw [lindex [mrd -value 0x40000000] 0]
  set ld [lindex [mrd -value 0x44A00000] 0]
  set now [format "switches=0x%02X to_hex=0x%08X" $sw $ld]
  if {$now ne $last} { puts "[expr {([clock milliseconds] - $t0) / 1000.0}] s  $now"; set last $now }
  after 50
}
