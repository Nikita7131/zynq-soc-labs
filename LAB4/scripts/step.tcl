# xsdb scripts/step.tcl ELF N REG... : load ELF, Single Step N times, print PC, the
# instruction and the chosen registers after each step (the Disassembly/Registers windows)
#   xsdb scripts/step.tcl sw/simple_program/simple_program.elf 8 r1 r2 r3
set elf [file normalize [lindex $argv 0]]
set n [lindex $argv 1]
set regs [lrange $argv 2 end]
proc reg {r} { return [lindex [string trim [rrd $r]] end] }
connect
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
memmap -addr 0x41200000 -size 0x40000 -flags 3; memmap -addr 0x80000000 -size 0x40000 -flags 3   ;# FPGA components on LWH2F / H2F
catch {stop}
dow $elf
set lst [split [exec /opt/Xilinx/2025.2/gnu/aarch32/lin/gcc-arm-none-eabi/bin/arm-none-eabi-objdump -d $elf] \n]
proc insn {pc} {
  global lst
  foreach l $lst { if {[regexp "^\\s*[format %x 0x$pc]:\\s+\\S+\\s+(.*)$" $l -> i]} { return [string trim $i] } }
  return ?
}
for {set i 0} {$i <= $n} {incr i} {
  set pc [reg pc]
  set line [format "%2d PC=%s %-34s" $i $pc [insn $pc]]
  foreach r $regs { append line " $r=[reg $r]" }
  puts $line
  if {$i < $n} { stp }
}
