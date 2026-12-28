# Startup entry point for the isolated Vivado GUI functional matrix.
set expdir [file normalize [file dirname [info script]]]
source [file join $expdir setup_gui_project.tcl]
source [file join $expdir run_gui_matrix.tcl]
