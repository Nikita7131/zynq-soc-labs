# xsdb tv/scripts/program.tcl : load the processor-less TV design into the PL
set root [file normalize [file dirname [info script]]/..]
connect
catch { jtag targets -set -filter {name =~ "*SMT2*" || name =~ "*Digilent*"}; jtag frequency 2000000 }
targets -set -nocase -filter {name =~ "xc7z020*"}
fpga -file $root/export/tv.bit
puts "state: [fpga -state]"
puts [fpga -config-status]
