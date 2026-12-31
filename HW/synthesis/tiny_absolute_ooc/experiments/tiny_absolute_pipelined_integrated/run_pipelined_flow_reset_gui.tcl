set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir setup_pipelined_gui.tcl]
tiny_pipeline_configure_flow_reset
launch_simulation -mode behavioral
restart
run all
close_sim
exit
