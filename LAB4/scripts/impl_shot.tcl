# vivado -mode gui -source scripts/impl_shot.tcl : picture of the implemented design (Device view)
source [file normalize [file dirname [info script]]]/gui_shots_procs.tcl
open_project $::root/vivado/comp_arm.xpr
open_run impl_1
after 20000 { raise_main; after 40000 { shot 02_implemented_device; exit } }
