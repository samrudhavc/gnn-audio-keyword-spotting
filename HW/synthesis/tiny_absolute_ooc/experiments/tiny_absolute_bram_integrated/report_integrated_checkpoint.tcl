# Report-only session for a checkpoint saved immediately after synth_design.
set run_dir [file normalize [lindex $argv 0]]
set checkpoint [file join $run_dir tiny_graph_pool_absolute_bram_synth.dcp]
if {![file exists $checkpoint]} { error "missing integrated synthesis checkpoint: $checkpoint" }
cd $run_dir
set_param general.maxThreads 1
open_checkpoint $checkpoint

set design_part [get_property PART [current_design]]
puts "REPORT_DESIGN=[get_property NAME [current_design]]"
puts "REPORT_PART=$design_part"
if {$design_part ne "xczu7ev-ffvc1156-2-e"} { error "unexpected checkpoint part: $design_part" }
set clocks [get_clocks -quiet clk]
if {[llength $clocks] == 0} { error "checkpoint does not contain expected clk constraint" }
puts "REPORT_CLOCKS=$clocks"
foreach clock $clocks { puts "REPORT_CLOCK_PERIOD=[get_property PERIOD $clock]" }

report_clocks -file [file join $run_dir clock_information.rpt]
check_timing -verbose -file [file join $run_dir timing_constraint_coverage.rpt]
report_exceptions -file [file join $run_dir timing_exceptions.rpt]
report_timing_summary -delay_type max -report_unconstrained \
    -check_timing_verbose -file [file join $run_dir setup_timing_summary.rpt]
report_timing_summary -delay_type min -report_unconstrained \
    -check_timing_verbose -file [file join $run_dir hold_timing_summary_preroute.rpt]
report_timing -delay_type max -max_paths 100 -nworst 3 \
    -path_type full_clock_expanded -input_pins -nets \
    -file [file join $run_dir worst_setup_paths.rpt]
report_timing -delay_type min -max_paths 100 -nworst 3 \
    -path_type full_clock_expanded -input_pins -nets \
    -file [file join $run_dir worst_hold_paths_preroute.rpt]
report_clock_utilization -file [file join $run_dir clock_utilization.rpt]
report_utilization -file [file join $run_dir utilization_from_checkpoint.rpt]
report_utilization -hierarchical -file [file join $run_dir utilization_hierarchical_from_checkpoint.rpt]
report_ram_utilization -file [file join $run_dir ram_utilization_from_checkpoint.rpt]

# Best-effort path-group reports. Flatten/rebuild can rename cells, so every
# missing hierarchy is recorded instead of silently claiming a path exists.
set groups [list \
    [list graph_feature *u_feature_gen*] \
    [list graph_edge *u_edges_gen*] \
    [list conv1 *conv1_stage*] \
    [list conv2 *conv2_stage*] \
    [list conv3 *conv3_stage*] \
    [list conv4 *conv4_stage*] \
    [list mean_pool *pool_stage*] \
    [list top_control *outstanding*]]
set gf [open [file join $run_dir hierarchy_timing_status.txt] w]
foreach group $groups {
    lassign $group label pattern
    set cells [get_cells -quiet -hier -filter "NAME =~ $pattern"]
    set outfile [file join $run_dir "timing_${label}.rpt"]
    if {[llength $cells] == 0} {
        puts $gf "$label: requested cell pattern '$pattern' unavailable in checkpoint"
    } elseif {[catch {report_timing -delay_type max -through $cells -max_paths 10 \
        -path_type full_clock_expanded -input_pins -file $outfile} message]} {
        puts $gf "$label: timing query unavailable: $message"
    } else {
        puts $gf "$label: query emitted $outfile"
    }
}
close $gf

if {[catch {report_drc -file [file join $run_dir drc.rpt]} message]} {
    puts "DRC_REPORT_FAILED: $message"
} else { puts "DRC_REPORT_COMPLETE" }
if {[catch {report_methodology -file [file join $run_dir methodology.rpt]} message]} {
    puts "METHODOLOGY_REPORT_UNAVAILABLE: $message"
} else { puts "METHODOLOGY_REPORT_COMPLETE" }
puts "CHECKPOINT_REPORTS_COMPLETE"
exit 0
