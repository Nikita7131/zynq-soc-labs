# vivado -mode gui -source scripts/open_gui.tcl : open the project with the block design shown
set root [file normalize [file dirname [info script]]/..]
open_project $root/vivado/component_tutorial.xpr
open_bd_design [get_files embedded_system.bd]
