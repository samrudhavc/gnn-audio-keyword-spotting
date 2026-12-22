set root [file normalize [file join [file dirname [info script]] ../../..]]
create_project tiny_conv1_setup_check2 [file join $root HW verification tiny_conv1_work gui_check2] -part xczu7ev-ffvc1156-2-e
source [file join $root HW verification tiny_conv1_work vivado_add_integration.tcl]
run all
close_sim
close_project
