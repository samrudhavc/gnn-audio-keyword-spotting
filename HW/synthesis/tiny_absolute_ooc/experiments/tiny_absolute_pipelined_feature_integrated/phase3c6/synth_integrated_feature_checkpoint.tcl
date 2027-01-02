set root [lindex $argv 0]
set here [file dirname [file normalize [info script]]]
set part xczu7ev-ffvc1156-2-e
set_param general.maxThreads 1
create_project -in_memory -part $part
proc inputs {name} {
    global here root
    set fd [open [file join $here $name.list]]
    set paths {}
    while {[gets $fd rel] >= 0} {
        set path [file join $root $rel]
        if {![file isfile $path]} {error "Missing $path"}
        lappend paths $path
    }
    close $fd
    return $paths
}
foreach src [inputs rtl] {puts "SOURCE=$src"; read_verilog -sv $src}
read_xdc [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]
set cmd [list synth_design -top accelerator_c5 -part $part -mode out_of_context -flatten_hierarchy rebuilt -generic MAX_EVENTS=16384]
foreach index {1 2 3 4} weight [inputs weights] {
    lappend cmd -generic "CONV${index}_WEIGHTS=\"$weight\""
}
puts "COMMAND=$cmd"
set start [clock seconds]
{*}$cmd
set elapsed [expr {[clock seconds]-$start}]
write_checkpoint accelerator_c5.dcp
puts "SYNTH_SECONDS=$elapsed SIZE=[file size accelerator_c5.dcp] [exec sha256sum accelerator_c5.dcp]"
report_utilization -hierarchical -file initial.rpt
puts "SYNTHESIS_CHECKPOINT_COMPLETE"
close_design
exit
