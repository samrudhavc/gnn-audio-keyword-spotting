if {[llength $argv] != 2} {error "usage: report_pipelined_int8_checkpoint.tcl <checkpoint.dcp> <report-directory>"}
set dcp [file normalize [lindex $argv 0]]
set out_dir [file normalize [lindex $argv 1]]
if {![file exists $dcp]} {error "checkpoint does not exist: $dcp"}
file mkdir $out_dir
cd $out_dir
open_checkpoint $dcp
report_utilization -file [file join $out_dir utilization.rpt]
report_utilization -hierarchical -file [file join $out_dir utilization_hierarchical.rpt]
report_timing_summary -delay_type max -report_unconstrained -file [file join $out_dir timing_summary_setup.rpt]
report_timing_summary -delay_type min -report_unconstrained -file [file join $out_dir timing_summary_hold.rpt]
report_timing -delay_type max -max_paths 50 -input_pins -path_type full_clock_expanded -file [file join $out_dir critical_paths_setup.rpt]
report_timing -delay_type min -max_paths 50 -input_pins -path_type full_clock_expanded -file [file join $out_dir critical_paths_hold.rpt]
report_clocks -file [file join $out_dir clocks.rpt]
catch {check_timing -verbose -file [file join $out_dir check_timing.rpt]}
catch {report_ram_utilization -file [file join $out_dir ram_utilization.rpt]}
catch {report_drc -file [file join $out_dir drc.rpt]}
catch {report_design_analysis -logic_level_distribution -file [file join $out_dir logic_levels.rpt]}
puts "REPORTING_COMPLETE checkpoint=$dcp"
exit 0
