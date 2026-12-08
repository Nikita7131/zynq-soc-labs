# xsdb scripts/sram_test.tcl : write/read the Onchip_SRAM (256 KB at 0x80000000, H2F bridge)
connect
targets -set -nocase -filter {name =~ "APU*"}
memmap -addr 0x80000000 -size 0x40000 -flags 3
set words {0x12345678 0xDEADBEEF 0xA5A5A5A5 0x00C0FFEE}
foreach off {0x0 0x1000 0x20000 0x3FFF0} {
  mwr [expr {0x80000000 + $off}] $words
  set r [mrd -value [expr {0x80000000 + $off}] 4]
  puts [format "0x%08X: %s  %s" [expr {0x80000000 + $off}] [lmap v $r {format 0x%08X $v}] [expr {[lmap v $r {format 0x%08X $v}] eq [lmap v $words {format 0x%08X $v}] ? "OK" : "MISMATCH"}]]
}
