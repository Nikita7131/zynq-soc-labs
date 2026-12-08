# vivado -mode gui -source scripts/open_gui.tcl : open the project with the block design shown
set root [file normalize [file dirname [info script]]/..]
open_project $root/vivado/lights.xpr
open_bd_design [get_files mb_system.bd]
