# vivado -mode batch -source scripts/export_bd.tcl : block diagram + schematic images for the report
set root [file normalize [file dirname [info script]]/..]
open_project $root/vivado/lights.xpr
open_bd_design [get_files mb_system.bd]
puts [help write_bd_layout]
write_bd_layout -force -format pdf -orientation landscape $root/report_img/mb_system_bd.pdf
write_bd_layout -force -format svg $root/report_img/mb_system_bd.svg
