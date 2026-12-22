set root [file normalize [file join [file dirname [info script]] ../../..]]
open_project [file join $root VIVADO Tiny_Graph_Verification Tiny_Graph_Verification.xpr]
save_project_as Tiny_Graph_Integration_Check [file join $root HW verification tiny_conv1_work project_copy]
source [file join $root HW verification tiny_conv1_work vivado_add_integration.tcl]
run all
close_sim
close_project
