set_param general.maxThreads 1
set root [lindex $argv 0]
set f [open [file join [file dirname [info script]] sources.txt]]
while {[gets $f src] >= 0} {read_verilog -sv [file join $root $src]}
close $f
read_xdc [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]
set start [clock seconds]
synth_design -top feature_gen_tiny_absolute_pipelined -part xczu7ev-ffvc1156-2-e -mode out_of_context -flatten_hierarchy rebuilt
set elapsed [expr {[clock seconds]-$start}]
write_checkpoint feature.dcp
puts "SYNTH_SECONDS=$elapsed SIZE=[file size feature.dcp] [exec sha256sum feature.dcp]"
report_utilization -hierarchical -file initial.rpt
close_design
exit
