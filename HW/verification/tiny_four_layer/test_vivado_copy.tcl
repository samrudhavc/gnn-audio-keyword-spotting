set root [file normalize [file join [file dirname [info script]] ../../..]]
open_project [file join $root VIVADO Tiny_Graph_Verification Tiny_Graph_Verification.xpr]
save_project_as Tiny_Four_Layer_Check [file join $root HW verification tiny_four_layer gui_project]
set dataset integrated_directed
set event_count 32
source [file join $root HW verification tiny_four_layer vivado_four_layer.tcl]
run all
close_sim
close_project
