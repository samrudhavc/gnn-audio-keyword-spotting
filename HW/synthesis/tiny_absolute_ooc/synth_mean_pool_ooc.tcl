# Standalone OOC synthesis of the verified shared-divider mean pool.
if {[llength $argv] != 1} {
    error "usage: synth_mean_pool_ooc.tcl <result-directory>"
}
set out_dir [file normalize [lindex $argv 0]]
set root [file normalize [file join [file dirname [file normalize [info script]]] .. .. ..]]
set part xczu7ev-ffvc1156-2-e
set rtl [file join $root HW src tiny_mean_pool.sv]
set xdc [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]
set top tiny_mean_pool
set channels 64
set max_events 16384
set count_width 15
set sum_width 22
foreach p [list $rtl $xdc] {
    if {![file exists $p]} {error "missing synthesis dependency: $p"}
}
file mkdir $out_dir
cd $out_dir
set_param general.maxThreads 1
puts "OOC_TOP=$top"
puts "OOC_PART=$part"
puts "OOC_THREADS=1"
puts "OOC_CLOCK_NS=10.000"
puts "OOC_RTL=$rtl"
puts "OOC_XDC=$xdc"
puts "OOC_GENERIC CHANNELS=$channels"
puts "OOC_GENERIC MAX_EVENTS=$max_events"
puts "OOC_GENERIC COUNT_WIDTH=$count_width"
puts "OOC_GENERIC SUM_WIDTH=$sum_width"
create_project -in_memory -part $part
read_verilog -sv $rtl
read_xdc $xdc
set args [list synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt]
foreach {name value} [list CHANNELS $channels MAX_EVENTS $max_events COUNT_WIDTH $count_width SUM_WIDTH $sum_width] {
    lappend args -generic "$name=$value"
}
puts "SYNTHESIS_COMMAND=$args"
set start_ms [clock milliseconds]
if {[catch {{*}$args} message options]} {
    puts stderr "SYNTHESIS_FAILED: $message"
    puts stderr $options
    exit 1
}
puts "SYNTH_DESIGN_ELAPSED_SECONDS=[expr {([clock milliseconds]-$start_ms)/1000.0}]"
report_utilization -file [file join $out_dir utilization.rpt]
report_utilization -hierarchical -file [file join $out_dir utilization_hierarchical.rpt]
report_timing_summary -delay_type max -report_unconstrained -file [file join $out_dir timing_summary.rpt]
report_timing -delay_type max -max_paths 50 -input_pins -path_type full_clock_expanded \
    -file [file join $out_dir critical_paths.rpt]
if {[catch {report_ram_utilization -file [file join $out_dir ram_utilization.rpt]} message]} {
    puts "RAM_REPORT_UNAVAILABLE: $message"
}
if {[catch {report_drc -file [file join $out_dir drc.rpt]} message]} {
    puts "DRC_REPORT_UNAVAILABLE: $message"
}
if {[catch {report_design_analysis -logic_level_distribution -file [file join $out_dir logic_levels.rpt]} message]} {
    puts "LOGIC_LEVEL_REPORT_UNAVAILABLE: $message"
}
puts "SYNTHESIS_COMPLETE top=$top"
exit 0
