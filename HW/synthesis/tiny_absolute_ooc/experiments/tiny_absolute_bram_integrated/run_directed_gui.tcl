set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir setup_integrated_gui.tcl]

# First run the 32-event fixture. The process stays sequential: each simulation
# is closed before the second top is elaborated and launched.
tiny_bram_configure directed
launch_simulation -mode behavioral
run all
close_sim

tiny_bram_configure flow_reset
launch_simulation -mode behavioral
run all
close_sim

puts {Directed and flow/reset runs finished; review the run summaries for $finish.}
exit
