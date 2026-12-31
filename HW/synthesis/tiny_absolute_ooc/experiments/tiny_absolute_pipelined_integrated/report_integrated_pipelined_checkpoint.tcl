set run_dir [file normalize [lindex $argv 0]]
set checkpoint [file join $run_dir tiny_graph_pool_absolute_pipelined_synth.dcp]
if {![file exists $checkpoint]} { error "missing integrated pipelined DCP: $checkpoint" }
cd $run_dir
set_param general.maxThreads 1
open_checkpoint $checkpoint
set design_part [get_property PART [current_design]]
puts "REPORT_DESIGN=[get_property NAME [current_design]]"
puts "REPORT_PART=$design_part"
if {$design_part ne "xczu7ev-ffvc1156-2-e"} { error "unexpected part $design_part" }
set clocks [get_clocks -quiet clk]
if {[llength $clocks] == 0} { error "expected 10 ns clock absent" }
puts "REPORT_CLOCKS=$clocks"
foreach clock $clocks { puts "REPORT_CLOCK_PERIOD=[get_property PERIOD $clock]" }
report_clocks -file [file join $run_dir clock_information.rpt]
check_timing -verbose -file [file join $run_dir timing_constraint_coverage.rpt]
report_exceptions -file [file join $run_dir timing_exceptions.rpt]
report_timing_summary -delay_type max -report_unconstrained -check_timing_verbose -file [file join $run_dir setup_timing_summary.rpt]
report_timing_summary -delay_type min -report_unconstrained -check_timing_verbose -file [file join $run_dir hold_timing_summary_preroute.rpt]
report_timing -delay_type max -max_paths 100 -nworst 3 -path_type full_clock_expanded -input_pins -nets -file [file join $run_dir worst_setup_paths.rpt]
report_timing -delay_type min -max_paths 100 -nworst 3 -path_type full_clock_expanded -input_pins -nets -file [file join $run_dir worst_hold_paths_preroute.rpt]
report_clock_utilization -file [file join $run_dir clock_utilization.rpt]
report_utilization -file [file join $run_dir utilization_from_checkpoint.rpt]
report_utilization -hierarchical -file [file join $run_dir utilization_hierarchical_from_checkpoint.rpt]
report_ram_utilization -file [file join $run_dir ram_utilization_from_checkpoint.rpt]
set groups [list [list feature *feature_gen*] [list conv1 *conv1_stage*] [list conv2 *conv2_stage*] [list conv3 *conv3_stage*] [list conv4 *conv4_stage*] [list pool *pool_stage*]]
set f [open [file join $run_dir hierarchy_timing_status.txt] w]
foreach group $groups {
    lassign $group label pattern
    set cells [get_cells -quiet -hier -filter "NAME =~ $pattern"]
    if {![llength $cells]} {
        puts $f "$label: hierarchy pattern unavailable: $pattern"
    } else {
        set out [file join $run_dir "timing_$label.rpt"]
        if {[catch {report_timing -delay_type max -through $cells -max_paths 10 -path_type full_clock_expanded -input_pins -file $out} m]} {
            puts $f "$label: report unavailable: $m"
        } else { puts $f "$label: emitted $out" }
    }
}
close $f
if {[catch {report_drc -file [file join $run_dir drc.rpt]} m]} { puts "DRC_REPORT_FAILED=$m" } else { puts "DRC_REPORT_COMPLETE" }
if {[catch {report_methodology -file [file join $run_dir methodology.rpt]} m]} { puts "METHODOLOGY_UNAVAILABLE=$m" } else { puts "METHODOLOGY_COMPLETE" }
puts "CHECKPOINT_REPORTS_COMPLETE"
exit 0
