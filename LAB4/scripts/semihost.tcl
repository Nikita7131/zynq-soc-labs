# xsdb scripts/semihost.tcl ELF : load and run an ARM program with semihosting -
# the "Terminal device = Semihosting" of Monitor Program.
#
# The Xilinx hw_server has no built-in ARM semihosting, so this script is the
# debugger half of it. A semihosting call is "SVC 0x123456" (ARM) / "SVC 0xAB"
# (Thumb) with the operation in R0 and the parameter (block) address in R1.
# The SVC exception goes to the vector at 0x00000008, where a hardware
# breakpoint stops the core; the script reads R0/R1, does the operation on the
# PC (terminal, clock), puts the result in R0 and returns to the instruction
# after the SVC: CPSR <- SPSR_svc, PC <- LR_svc.
# The program must call SVC from a mode other than SVC (sw/common/sys_start.s
# switches to System mode), otherwise the SVC exception overwrites its LR.
set elf [file normalize [lindex $argv 0]]
set NM /opt/Xilinx/2025.2/gnu/aarch32/lin/gcc-arm-none-eabi/bin/arm-none-eabi-nm

# heap after the program (symbol "end"), stack at the top of DDR
set heap_base [scan [lindex [regexp -inline -line {^([0-9a-f]+) . end$} [exec $NM $elf]] 1] %x]
set heap_limit  0x1F000000
set stack_base  0x1FFFFFF0
set stack_limit 0x1F000000

proc reg {args} { return [scan [lindex [string trim [rrd {*}$args]] end] %x] }
proc rd32 {a} { return [lindex [mrd -value $a] 0] }
proc rdbytes {a n} {
  if {$n <= 0} { return "" }
  set s ""
  foreach b [mrd -size b -value $a $n] { append s [format %c $b] }
  return $s
}
proc rdstr {a} {
  set s ""
  while 1 {
    set chunk [rdbytes $a 64]
    set z [string first "\0" $chunk]
    if {$z >= 0} { return "$s[string range $chunk 0 [expr {$z - 1}]]" }
    append s $chunk; incr a 64
  }
}
proc wrbytes {a s} {
  if {$s eq ""} return
  set l {}
  foreach c [split $s ""] { scan $c %c v; lappend l $v }
  mwr -size b $a $l
}

set t0 [clock milliseconds]
set stdin_buf ""
proc semihost {op p} {
  global t0 stdin_buf heap_base heap_limit stack_base stack_limit
  switch -- $op {
    1 {   ;# SYS_OPEN: ":tt" is the terminal; mode 0-3 read, 4-7 write, 8-11 append
      set name [rdstr [rd32 $p]]
      set mode [rd32 [expr {$p + 4}]]
      if {$name eq ":tt"} { return [expr {$mode < 4 ? 1 : ($mode < 8 ? 2 : 3)}] }
      return -1 }
    2 { return 0  ;# SYS_CLOSE }
    3 { puts -nonewline [rdbytes $p 1]; flush stdout; return 0  ;# SYS_WRITEC }
    4 { puts -nonewline [rdstr $p]; flush stdout; return 0  ;# SYS_WRITE0 }
    5 {   ;# SYS_WRITE: [handle, buf, len] -> bytes NOT written
      set n [rd32 [expr {$p + 8}]]
      puts -nonewline [rdbytes [rd32 [expr {$p + 4}]] $n]; flush stdout
      return 0 }
    6 {   ;# SYS_READ: [handle, buf, len] -> bytes NOT read; a line from the terminal
      set n [rd32 [expr {$p + 8}]]
      if {$stdin_buf eq ""} {
        if {[gets stdin line] < 0} { return $n  ;# end of input }
        set stdin_buf "$line\n"
      }
      set got [string range $stdin_buf 0 [expr {$n - 1}]]
      set stdin_buf [string range $stdin_buf [string length $got] end]
      wrbytes [rd32 [expr {$p + 4}]] $got
      return [expr {$n - [string length $got]}] }
    7 { set c [read stdin 1]; scan $c %c v; return $v  ;# SYS_READC }
    9 { return 1  ;# SYS_ISTTY }
    10 { return 0  ;# SYS_SEEK }
    12 { return 0  ;# SYS_FLEN }
    16 { return [expr {([clock milliseconds] - $t0) / 10}]  ;# SYS_CLOCK, 1/100 s }
    17 { return [clock seconds]  ;# SYS_TIME, s since 1970 }
    19 { return 0  ;# SYS_ERRNO }
    21 {   ;# SYS_GET_CMDLINE: [buf, len] -> empty command line
      mwr -size b [rd32 $p] 0
      mwr [expr {$p + 4}] 0
      return 0 }
    22 {   ;# SYS_HEAPINFO: R1 -> pointer to {heap base, heap limit, stack base, stack limit}
      mwr [rd32 $p] [list $heap_base $heap_limit $stack_base $stack_limit]
      return 0 }
    24 { return "exit"  ;# SYS_EXIT }
    default { puts stderr "\n\[semihost: unsupported operation $op\]"; return -1 }
  }
}

connect
targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
catch {stop}
memmap -addr 0x41200000 -size 0x40000 -flags 3; memmap -addr 0x80000000 -size 0x40000 -flags 3   ;# FPGA components on LWH2F / H2F
catch {bpremove -all}
dow $elf
# vectors: 0x4 undefined, 0x8 SVC (semihosting), 0xC/0x10 aborts
set vec {0x4 "undefined instruction" 0x8 svc 0xc "prefetch abort" 0x10 "data abort"}
foreach {a name} $vec { bpadd -addr $a -type hw }
con

while 1 {
  while {[string match "Running*" [state]]} { after 2 }
  set pc [reg pc]
  if {$pc != 8} {
    foreach {a name} $vec { if {$pc == $a} { puts stderr "\n\[exception: $name, PC=[format 0x%X $pc]\]" } }
    break
  }
  set lr   [reg svc lr]
  set spsr [reg svc spsr]
  set op [reg r0]
  set res [semihost $op [reg r1]]
  if {$res eq "exit"} { puts "\n\[program exited\]"; break }
  rwr r0 [expr {$res & 0xFFFFFFFF}]
  rwr cpsr $spsr
  rwr pc $lr
  con
}
