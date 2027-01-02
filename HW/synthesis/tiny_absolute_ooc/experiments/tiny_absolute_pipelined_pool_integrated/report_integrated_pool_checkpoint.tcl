set run_dir [file normalize [lindex $argv 0]]
set checkpoint [file join $run_dir tiny_graph_pool_absolute_pipelined_pool_synth.dcp]
if {![file isfile $checkpoint]} { error "missing integrated pooled DCP: $checkpoint" }
cd $run_dir
set_param general.maxThreads 1
open_checkpoint $checkpoint
set design_part [get_property PART [current_design]]
set design_name [get_property NAME [current_design]]
puts "REPORT_DESIGN=$design_name"
puts "REPORT_PART=$design_part"
if {$design_part ne "xczu7ev-ffvc1156-2-e"} { error "unexpected part $design_part" }
if {$design_name ne "checkpoint_tiny_graph_pool_absolute_pipelined_pool_synth"} { error "unexpected checkpoint design $design_name" }
puts "REPORT_SOURCE_TOP=tiny_graph_pool_absolute_pipelined_pool (verified from synthesis command and saved checkpoint identity)"
foreach expected_scope {conv1_stage conv2_stage conv3_stage conv4_stage pool_stage} {
    set scope_cells [get_cells -quiet -hier -filter "NAME =~ *${expected_scope}*"]
    puts "REPORT_HIERARCHY_SCOPE=$expected_scope CELL_COUNT=[llength $scope_cells]"
    if {[llength $scope_cells] == 0} { error "expected integrated hierarchy scope missing: $expected_scope" }
}
set clocks [get_clocks -quiet clk]
if {[llength $clocks] == 0} { error "expected 10 ns clock absent" }
foreach clock $clocks {
    set period [get_property PERIOD $clock]
    puts "REPORT_CLOCK=$clock PERIOD_NS=$period"
    if {abs($period - 10.0) > 0.001} { error "unexpected clock period $period" }
}
report_clocks -file [file join $run_dir clock_information.rpt]
check_timing -verbose -file [file join $run_dir timing_constraint_coverage.rpt]
report_exceptions -file [file join $run_dir timing_exceptions.rpt]
report_timing_summary -delay_type max -report_unconstrained -check_timing_verbose -file [file join $run_dir setup_timing_summary.rpt]
report_timing_summary -delay_type min -report_unconstrained -check_timing_verbose -file [file join $run_dir hold_timing_summary_preroute.rpt]
report_timing -delay_type max -max_paths 100 -nworst 3 -path_type full_clock_expanded -input_pins -file [file join $run_dir worst_setup_paths.rpt]
report_timing -delay_type min -max_paths 100 -nworst 3 -path_type full_clock_expanded -input_pins -file [file join $run_dir worst_hold_paths_preroute.rpt]
report_clock_utilization -file [file join $run_dir clock_utilization.rpt]
report_utilization -file [file join $run_dir utilization.rpt]
report_utilization -hierarchical -file [file join $run_dir utilization_hierarchical.rpt]
if {[catch {report_ram_utilization -file [file join $run_dir ram_utilization.rpt]} message]} {
    set f [open [file join $run_dir ram_utilization_status.txt] w]
    puts $f "UNAVAILABLE: $message"
    close $f
}
if {[catch {report_drc -file [file join $run_dir drc.rpt]} message]} {
    puts "DRC_REPORT_FAILED=$message"
} else { puts "DRC_REPORT_COMPLETE" }
if {[catch {report_methodology -file [file join $run_dir methodology.rpt]} message]} {
    set f [open [file join $run_dir methodology_status.txt] w]
    puts $f "UNAVAILABLE: $message"
    close $f
} else { puts "METHODOLOGY_COMPLETE" }

set scopes [list \
    [list graph_feature {*feature_gen*}] \
    [list graph_wrapper {*generate_graph*}] \
    [list conv1 {*conv1_stage*}] \
    [list conv2 {*conv2_stage*}] \
    [list conv3 {*conv3_stage*}] \
    [list conv4 {*conv4_stage*}] \
    [list pool_all {*pool_stage*}] \
    [list pool_divider {*pool_stage*divider*}] \
    [list pool_divider_bit_stages {*pool_stage*divider*g_quotient_bit*}] \
    [list pool_retirement {*pool_stage*out_features_reg*}]]
set status_file [open [file join $run_dir scoped_timing_status.txt] w]
foreach scope $scopes {
    lassign $scope label pattern
    set cells [get_cells -quiet -hier -filter "NAME =~ $pattern"]
    if {[llength $cells] == 0} {
        puts $status_file "$label: EMPTY_SCOPE pattern=$pattern"
        continue
    }
    if {[catch {set paths [get_timing_paths -quiet -delay_type max -max_paths 10 -through $cells]} message]} {
        puts $status_file "$label: QUERY_ERROR $message"
        continue
    }
    if {[llength $paths] == 0} {
        puts $status_file "$label: NO_CONSTRAINED_PATHS cells=[llength $cells] pattern=$pattern"
        continue
    }
    set report_file [file join $run_dir "timing_${label}.rpt"]
    if {[catch {report_timing -delay_type max -through $cells -max_paths 10 -nworst 1 -path_type full_clock_expanded -input_pins -file $report_file} message]} {
        puts $status_file "$label: REPORT_ERROR $message"
    } else {
        puts $status_file "$label: REPORTED paths=[llength $paths] cells=[llength $cells] file=$report_file"
    }
}
close $status_file
puts "CHECKPOINT_REPORTS_COMPLETE"
exit 0
