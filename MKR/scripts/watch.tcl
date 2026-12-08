# xsdb scripts/watch.tcl [seconds] : LEDs and the HEX register (decoded) while the program runs
set secs [expr {[llength $argv] ? [lindex $argv 0] : 10}]
connect
targets -set -filter {name =~ "MicroBlaze*#0"}
proc dig {s} { foreach {v c} {0x3F 0 0x06 1 0x5B 2 0x4F 3 0x66 4 0x6D 5 0x7D 6 0x07 7 0x7F 8 0x6F 9 0x00 " " 0x40 -} { if {$s == $v} { return $c } }; return ? }
set last ""; set t0 [clock milliseconds]
while {[clock milliseconds] - $t0 < $secs * 1000} {
  set l [lindex [mrd -value 0x40000000] 0]; set h [lindex [mrd -value 0x40010000] 0]
  set txt "[dig [expr {($h>>24)&0x7F}]][dig [expr {($h>>16)&0x7F}]][dig [expr {($h>>8)&0x7F}]][dig [expr {$h&0x7F}]]"
  set now [format "LEDS=%3d (0x%02X)  HEX=\[%s\]" $l $l $txt]
  if {$now ne $last} { puts [format "%6.2f s  %s" [expr {([clock milliseconds] - $t0) / 1000.0}] $now]; set last $now }
  after 30
}
