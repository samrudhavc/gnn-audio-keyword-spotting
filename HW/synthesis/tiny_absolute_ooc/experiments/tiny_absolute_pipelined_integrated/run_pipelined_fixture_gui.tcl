set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir setup_pipelined_gui.tcl]
set dataset [lindex $argv 0]
set n [lindex $argv 1]
set samples [lindex $argv 2]
set capture [lindex $argv 3]
if {$dataset eq "" || $n eq "" || $samples eq ""} {error "Usage: vivado -mode gui -source run_pipelined_fixture_gui.tcl -tclargs DATASET EVENTS SAMPLES CAPTURE"}
tiny_pipeline_configure_fixture $dataset $n $samples $capture
launch_simulation -mode behavioral
restart
run all
close_sim
exit
