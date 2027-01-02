if {[llength $argv] != 2} {
    error "usage: report_pipelined_pool_checkpoint.tcl <checkpoint.dcp> <report-directory>"
}
set dcp [file normalize [lindex $argv 0]]
set out_dir [file normalize [lindex $argv 1]]
if {![file exists $dcp]} {error "checkpoint does not exist: $dcp"}
set_param general.maxThreads 1
file mkdir $out_dir
cd $out_dir
open_checkpoint $dcp
set design_part [get_property PART [current_design]]
set design_name [get_property NAME [current_design]]
if {$design_part ne "xczu7ev-ffvc1156-2-e"} {
    error "checkpoint part mismatch: expected xczu7ev-ffvc1156-2-e, got $design_part"
}
set clocks [get_clocks -quiet]
if {[llength $clocks] == 0} {error "checkpoint has no clocks"}
set clock_rows {}
foreach clk $clocks {
    lappend clock_rows "[get_property NAME $clk] period_ns=[get_property PERIOD $clk]"
}
set fh [open [file join $out_dir checkpoint_identity.txt] w]
puts $fh "checkpoint=$dcp"
puts $fh "design=$design_name"
puts $fh "part=$design_part"
puts $fh "clocks=[join $clock_rows {; }]"
close $fh

report_utilization -file [file join $out_dir utilization.rpt]
report_utilization -hierarchical -file [file join $out_dir utilization_hierarchical.rpt]
report_ram_utilization -file [file join $out_dir ram_utilization.rpt]
report_timing_summary -delay_type max -report_unconstrained -file [file join $out_dir timing_summary_setup.rpt]
report_timing_summary -delay_type min -report_unconstrained -file [file join $out_dir timing_summary_hold.rpt]
report_timing -delay_type max -max_paths 100 -nworst 1 -input_pins -path_type full_clock_expanded \
    -file [file join $out_dir worst_setup_paths.rpt]
report_timing -delay_type min -max_paths 100 -nworst 1 -input_pins -path_type full_clock_expanded \
    -file [file join $out_dir worst_hold_paths.rpt]
report_clocks -file [file join $out_dir clocks.rpt]
check_timing -verbose -file [file join $out_dir check_timing.rpt]
report_drc -file [file join $out_dir drc.rpt]
report_methodology -file [file join $out_dir methodology.rpt]
report_design_analysis -logic_level_distribution -file [file join $out_dir logic_levels.rpt]

# Write a mapped sequential-cell name inventory so later path attribution can
# be checked against actual netlist names rather than inferred from RTL alone.
set fh [open [file join $out_dir sequential_cell_inventory.rpt] w]
foreach cell [get_cells -hier -filter {IS_SEQUENTIAL == 1}] {
    puts $fh [get_property NAME $cell]
}
close $fh

# Scoped path reports are attempted only when both endpoint collections exist.
# An empty or unroutable group is explicitly recorded instead of fabricating slack.
proc report_scope {label source_pattern destination_pattern out_dir {source_pin Q} {destination_pin D}} {
    set source_pins [get_pins -quiet -hier -filter "NAME =~ *${source_pattern}*/${source_pin}"]
    set destination_pins [get_pins -quiet -hier -filter "NAME =~ *${destination_pattern}*/${destination_pin}"]
    set path [file join $out_dir "scope_${label}.rpt"]
    if {[llength $source_pins] == 0 || [llength $destination_pins] == 0} {
        set fh [open $path w]
        puts $fh "SCOPED_PATH_UNAVAILABLE label=$label source_pins=[llength $source_pins] destination_pins=[llength $destination_pins]"
        close $fh
        puts "SCOPED_PATH_UNAVAILABLE label=$label source_pins=[llength $source_pins] destination_pins=[llength $destination_pins]"
        return
    }
    if {[catch {
        report_timing -delay_type max -from $source_pins -to $destination_pins \
            -max_paths 20 -nworst 1 -input_pins -path_type full_clock_expanded -file $path
    } message]} {
        set fh [open $path w]
        puts $fh "SCOPED_PATH_UNAVAILABLE label=$label reason=$message"
        close $fh
        puts "SCOPED_PATH_UNAVAILABLE label=$label reason=$message"
    } else {
        set fh [open $path r]
        set contents [read $fh]
        close $fh
        if {[string first "No timing paths found" $contents] >= 0} {
            puts "SCOPED_PATH_UNAVAILABLE label=$label reason=no_timing_paths source_pins=[llength $source_pins] destination_pins=[llength $destination_pins]"
        } else {
            puts "SCOPED_PATH_REPORTED label=$label source_pins=[llength $source_pins] destination_pins=[llength $destination_pins]"
        }
    }
}
report_scope accum_to_divider sums_reg remainder_pipe $out_dir
report_scope sum_accumulation sums_reg sums_reg $out_dir
for {set stage 0} {$stage < 8} {incr stage} {
    set next_stage [expr {$stage + 1}]
    report_scope "divider_stage_${stage}_remainder" "remainder_pipe_reg?${stage}?" "remainder_pipe_reg?${next_stage}?" $out_dir
    report_scope "divider_stage_${stage}_denominator" "denominator_pipe_reg?${stage}?" "remainder_pipe_reg?${next_stage}?" $out_dir
}
report_scope divider_to_rounding quotient_pipe out_features_reg $out_dir
report_scope remainder_to_rounding remainder_pipe out_features_reg $out_dir
report_scope denominator_to_rounding denominator_pipe out_features_reg $out_dir
report_scope count_to_divider count_reg denominator_pipe_reg?0? $out_dir
report_scope channel_issue issue_channel channel_pipe_reg?0? $out_dir
report_scope channel_retirement channel_pipe_reg?8? out_features_reg $out_dir Q CE
report_scope output_control FSM_sequential_state_reg out_features_reg $out_dir Q CE

puts "REPORTING_COMPLETE checkpoint=$dcp design=$design_name part=$design_part clocks=[join $clock_rows {; }]"
exit 0
