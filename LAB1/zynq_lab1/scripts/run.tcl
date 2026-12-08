# xsdb script, analog of Intel FPGA Monitor Program "Download system" + "Compile & Load":
#   xsdb scripts/run.tcl sw/lights/lights.elf            program FPGA, load, run
#   xsdb scripts/run.tcl sw/dotprod/dotprod.elf -check   ... then stop and print DOT_PRODUCT
#   xsdb scripts/run.tcl sw/lights/lights.elf -nofpga    keep the bitstream, reload the program
# Single stepping by hand (interactive xsdb):
#   connect; targets -set -filter {name =~ "MicroBlaze*#0"}
#   rst -processor; dow sw/dotprod/dotprod.elf
#   stp / nxt (one instruction), rrd (registers), mrd 0x74 (memory), con / stop
set root [file normalize [file dirname [info script]]/..]
set elf [file normalize [lindex $argv 0]]
set opts [lrange $argv 1 end]

connect
# JTAG-SMT2 on this board is reliable at 2 MHz
catch { jtag targets -set -filter {name =~ "*SMT2*" || name =~ "*Digilent*"}; jtag frequency 2000000 }

if {"-nofpga" ni $opts} {
  targets -set -filter {name =~ "xc7z020*"}
  fpga -file $root/export/lights.bit
  after 500
}
targets
targets -set -filter {name =~ "MicroBlaze*#0"}
catch {stop}
rst -processor
dow $elf
puts "PC = [rrd pc]"

if {"-check" in $opts} {
  con
  after 200
  stop
  # DOT_PRODUCT symbol address from the ELF
  set addr [exec /opt/Xilinx/2025.2/gnu/microblaze/lin/bin/mb-nm $elf | grep " DOT_PRODUCT$" | cut -d " " -f 1]
  set v [lindex [mrd -value 0x$addr] 0]
  puts [format "DOT_PRODUCT @0x%s = %d (0x%X)" $addr $v $v]
  puts [rrd]
} else {
  con
  puts "running"
}
