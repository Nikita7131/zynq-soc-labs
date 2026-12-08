# xsdb scripts/peek.tcl : show the running MicroBlaze state without reloading
connect
targets
targets -set -filter {name =~ "MicroBlaze*#0"}
stop
puts "PC        = [rrd pc]"
puts "switches  = [mrd 0x40010000]"
puts "leds      = [mrd 0x40000000]"
puts [rrd r5]; puts [rrd r6]; puts [rrd r7]
con
