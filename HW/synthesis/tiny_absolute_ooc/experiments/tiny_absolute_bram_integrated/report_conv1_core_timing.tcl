# Supplement the complete checkpoint reports with a query scoped only to the
# inner golden Conv1 instance, excluding its graph-generation frontend.
set run_dir [file normalize [lindex $argv 0]]
set checkpoint [file join $run_dir tiny_graph_pool_absolute_bram_synth.dcp]
if {![file exists $checkpoint]} { error "missing checkpoint: $checkpoint" }
cd $run_dir
set_param general.maxThreads 1
open_checkpoint $checkpoint
set cells [get_cells -quiet -hier -filter {NAME =~ *conv1_stage/conv1/*}]
set status [open [file join $run_dir conv1_core_timing_status.txt] w]
puts $status "checkpoint=$checkpoint"
puts $status "matching_inner_conv1_cells=[llength $cells]"
if {[llength $cells] == 0} {
    puts $status "Conv1 core path group unavailable after hierarchy rebuild"
    puts "CONV1_CORE_PATH_GROUP_UNAVAILABLE"
} elseif {[catch {report_timing -delay_type max -through $cells -max_paths 20 \
    -path_type full_clock_expanded -input_pins \
    -file [file join $run_dir timing_conv1_core.rpt]} message]} {
    puts $status "Conv1 core timing query failed: $message"
    puts "CONV1_CORE_TIMING_QUERY_FAILED=$message"
} else {
    puts $status "Conv1 core timing written to timing_conv1_core.rpt"
    puts "CONV1_CORE_TIMING_COMPLETE"
}
close $status
exit 0
