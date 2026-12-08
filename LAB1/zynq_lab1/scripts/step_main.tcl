# xsdb scripts/step.tcl ELF N REG... : load ELF, execute N single steps (stp), print PC,
# the disassembled instruction and the chosen registers after each one
#   xsdb scripts/step.tcl sw/lights/lights.elf 6 r5 r6 r7
#   xsdb scripts/step.tcl sw/dotprod/dotprod.elf 20 r5 r6 r7 r8 r9 r10 r11
set elf [file normalize [lindex $argv 0]]
set n [lindex $argv 1]
set regs [lrange $argv 2 end]
proc reg {r} { return [lindex [string trim [rrd $r]] end] }
connect
targets -set -filter {name =~ "MicroBlaze*#0"}
catch {stop}
rst -processor
dow $elf
# like Vitis Debug: run the BSP start-up code and stop at main
bpadd -addr &main
con -block -timeout 5
bpremove -all
set lst [split [exec /opt/Xilinx/2025.2/gnu/microblaze/lin/bin/mb-objdump -d $elf] \n]
proc insn {pc} {
  global lst
  foreach l $lst { if {[regexp "^\\s*[format %x 0x$pc]:\\s+\\S+\\s+(.*)$" $l -> i]} { return [string trim $i] } }
  return ?
}
for {set i 0} {$i <= $n} {incr i} {
  set pc [reg pc]
  set line [format "%2d PC=%s %-24s" $i $pc [insn $pc]]
  foreach r $regs { append line " $r=[reg $r]" }
  puts $line
  if {$i < $n} { stp }
}
