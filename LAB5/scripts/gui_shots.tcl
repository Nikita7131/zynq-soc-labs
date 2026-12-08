# vivado -mode gui -source scripts/gui_shots.tcl : report pictures (block design, implemented design), then exit
source [file normalize [file dirname [info script]]]/gui_shots_procs.tcl
open_project $::root/vivado/audio_system.xpr
open_bd_design [get_files audio_system_bd.bd]
after 25000 {
  raise_main
  after 5000 {
    shot 01_block_design
    write_bd_layout -force -format svg $::img/audio_system_bd.svg
    write_bd_layout -force -format pdf -orientation landscape $::img/audio_system_bd.pdf
    open_run impl_1
    after 20000 { raise_main; after 40000 { shot 02_implemented_device; exit } }
  }
}
