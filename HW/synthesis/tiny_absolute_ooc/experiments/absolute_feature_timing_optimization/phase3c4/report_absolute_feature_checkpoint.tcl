set_param general.maxThreads 1
open_checkpoint [lindex $argv 1]
report_utilization -file utilization.rpt
report_utilization -hierarchical -file hierarchy.rpt
report_clocks -file clocks.rpt
check_timing -verbose -file coverage.rpt
report_exceptions -file exceptions.rpt
foreach delay {max min} {
    report_timing_summary -delay_type $delay -report_unconstrained -check_timing_verbose -file summary_$delay.rpt
    report_timing -delay_type $delay -max_paths 50 -input_pins -path_type full_clock_expanded -file worst_$delay.rpt
}
report_drc -file drc.rpt
report_methodology -file methodology.rpt
foreach kind {ram_utilization clock_interaction} {
    if {[catch {report_$kind -file $kind.rpt} msg]} {puts "UNAVAILABLE $kind $msg"}
}
set inv [open mapping.tsv w]
set dsp [open dsp.rpt w]
set groups [dict create]
foreach c [get_cells -hierarchical] {
    set ref [get_property REF_NAME $c]
    set name [get_property NAME $c]
    puts $inv "$ref\t$name"
    if {[string match DSP* $ref]} {
        puts $dsp "$name $ref"
        foreach prop [list_property $c] {puts $dsp "$prop [get_property $prop $c]"}
    }
    if {[regexp {^FD} $ref]} {
        regsub {\[.*} $name {} key
        dict lappend groups $key $c
    } elseif {[regexp {^DSP_(A_B_DATA|M_DATA|OUTPUT)} $ref]} {
        dict lappend groups $name $c
    }
}
close $inv
close $dsp
file mkdir scopes
set idx [open scopes.tsv w]
set i 0
dict for {key cells} $groups {
    incr i
    puts $idx "$i\t$key\t[llength $cells]"
    report_timing -delay_type max -to $cells -max_paths 1 -input_pins -file scopes/$i.rpt
}
close $idx
close_design
exit
