# vivado -mode gui -source scripts/gui_shots.tcl : report pictures, then exit.
# Grabs this Vivado window (xwd) with the block design and with the implemented design,
# and exports the block diagram (write_bd_layout works only in GUI mode).
set ::root [file normalize [file dirname [info script]]/..]
set ::img $::root/report_img
file mkdir $::img
proc main_id {} {
  foreach line [split [exec xwininfo -root -tree] \n] {
    if {[regexp {^\s+(0x[0-9a-f]+) "video_system - .*Vivado 2025.2"} $line -> id]} {
      if {[catch {exec xprop -id $id _NET_WM_PID} p] || ![string match "*= [pid]" $p]} continue
      return $id
    }
  }
  return ""
}
proc raise_main {} { set id [main_id]; if {$id ne ""} { exec python3 $::root/scripts/xraise.py $id } }
proc shot {name} {
  # the Vivado main window of THIS process (_NET_WM_PID), restored and raised first
  foreach line [split [exec xwininfo -root -tree] \n] {
    if {[regexp {^\s+(0x[0-9a-f]+) "video_system - .*Vivado 2025.2"} $line -> id]} {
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
