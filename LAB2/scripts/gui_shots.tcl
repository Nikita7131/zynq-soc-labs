# vivado -mode gui -source scripts/gui_shots.tcl : report pictures, then exit.
# Grabs this Vivado window (xwd) with the block design and with the implemented design,
# and exports the block diagram (write_bd_layout works only in GUI mode).
set ::root [file normalize [file dirname [info script]]/..]
set ::img $::root/report_img
file mkdir $::img
proc shot {name} {
  # the Vivado main window of THIS process (_NET_WM_PID), restored and raised first
  foreach line [split [exec xwininfo -root -tree] \n] {
    if {[regexp {^\s+(0x[0-9a-f]+) "component_tutorial - .*Vivado 2025.2"} $line -> id]} {
      if {[catch {exec xprop -id $id _NET_WM_PID} p] || ![string match "*= [pid]" $p]} continue
      exec python3 $::root/scripts/xraise.py $id
      after 4000
      exec xwd -id $id -silent -out $::img/$name.xwd
      exec python3 $::root/scripts/xwd2png.py $::img/$name.xwd $::img/$name.png
      file delete $::img/$name.xwd
      puts "SHOT $name $id"
      return
    }
  }
  puts "SHOT $name: no window for pid [pid]"
}
open_project $::root/vivado/component_tutorial.xpr
open_bd_design [get_files embedded_system.bd]
after 25000 {
  shot 01_block_design
  write_bd_layout -force -format svg $::img/embedded_system_bd.svg
  write_bd_layout -force -format pdf -orientation landscape $::img/embedded_system_bd.pdf
  open_run impl_1
  after 25000 {
    shot 02_implemented_device
    exit
  }
}
