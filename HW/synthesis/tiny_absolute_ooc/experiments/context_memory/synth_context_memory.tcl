set part xczu7ev-ffvc1156-2-e
set top tiny_context_memory_bram
set out_dir [file normalize [lindex $argv 0]]
set root [file normalize [file join [file dirname [file normalize [info script]]] .. .. .. .. ..]]
set rtl [file join $root HW synthesis tiny_absolute_ooc experiments context_memory tiny_context_memory_bram.sv]
set xdc [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]

file mkdir $out_dir
cd $out_dir
set_param general.maxThreads 1
create_project -in_memory -part $part
read_verilog -sv $rtl
read_xdc $xdc
puts "MEMORY_TOP=$top"
puts "MEMORY_PART=$part"
puts "MEMORY_DEPTH=700"
puts "MEMORY_DATA_WIDTH=64"
puts "MEMORY_ADDR_WIDTH=10"
puts "MEMORY_RTL=$rtl"
puts "MEMORY_XDC=$xdc"

set start_time [clock seconds]
if {[catch {
    synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt \
        -generic DEPTH=700 -generic DATA_WIDTH=64 -generic ADDR_WIDTH=10
} message options]} {
    puts stderr "MEMORY_SYNTHESIS_FAILED: $message"
    puts stderr $options
    exit 1
}
puts "MEMORY_SYNTHESIS_ELAPSED_SECONDS=[expr {[clock seconds] - $start_time}]"
report_utilization -hierarchical -file [file join $out_dir utilization.rpt]
report_timing_summary -delay_type max -report_unconstrained \
    -file [file join $out_dir timing_summary.rpt]
if {[catch {report_ram_utilization -file [file join $out_dir ram_utilization.rpt]} message]} {
    puts "RAM_REPORT_UNAVAILABLE: $message"
}
if {[catch {report_drc -file [file join $out_dir drc.rpt]} message]} {
    puts "DRC_REPORT_UNAVAILABLE: $message"
}
puts "MEMORY_SYNTHESIS_COMPLETE"
exit 0
