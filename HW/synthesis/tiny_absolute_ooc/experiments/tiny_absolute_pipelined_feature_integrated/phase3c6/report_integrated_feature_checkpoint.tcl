set_param general.maxThreads 1
open_checkpoint [lindex $argv 1]
if {[get_property PART [current_design]] ne "xczu7ev-ffvc1156-2-e" ||
    [get_property PERIOD [get_clocks clk]] != 10.0} {error "Unexpected device or clock"}
foreach scope {conv1_stage conv2_stage conv3_stage conv4_stage pool_stage} {
    if {![llength [get_cells -quiet $scope]]} {error "Missing $scope"}
}
report_utilization -file utilization.rpt
report_utilization -hierarchical -file hierarchy.rpt
report_ram_utilization -file ram.rpt
report_clocks -file clocks.rpt
report_clock_utilization -file clock_utilization.rpt
check_timing -verbose -file coverage.rpt
report_exceptions -file exceptions.rpt
foreach type {max min} {
    report_timing_summary -delay_type $type -report_unconstrained -check_timing_verbose -file summary_$type.rpt
    report_timing -delay_type $type -max_paths 50 -nworst 1 -path_type full_clock_expanded -input_pins -file worst_$type.rpt
}
report_clock_interaction -file clock_interaction.rpt
report_drc -file drc.rpt
report_methodology -file methodology.rpt
set f [open cells.tsv w]
set all [get_cells -hierarchical]
foreach name [get_property NAME $all] ref [get_property REF_NAME $all] {
    puts $f "$ref\t$name"
}
close $f
set f [open dsp.tsv w]
puts $f "name\tAREG\tBREG\tCREG\tMREG\tPREG"
foreach c [get_cells -hier -filter {REF_NAME == DSP48E2}] {
    set props [list_property $c]
    set line [list $c]
    foreach key {AREG BREG CREG MREG PREG} {
        if {$key in $props} {lappend line [get_property $key $c]} else {lappend line NA}
    }
    puts $f [join $line "\t"]
}
close $f
set f [open violations.tsv w]
puts $f "slack\tstart\tend"
foreach p [get_timing_paths -quiet -delay_type max -slack_lesser_than 0 -max_paths 5000 -nworst 1] {
    puts $f "[get_property SLACK $p]\t[get_property STARTPOINT_PIN $p]\t[get_property ENDPOINT_PIN $p]"
}
close $f
puts "REPORT_COMPLETE"
close_design
exit
