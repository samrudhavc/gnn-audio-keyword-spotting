# One isolated OOC synthesis of the verified BRAM-backed experimental Conv2.
# argv[0] is a unique persistent result directory supplied by the wrapper.
if {[llength $argv] != 1} {error "usage: synth_conv2_bram.tcl <result-directory>"}
set out_dir [file normalize [lindex $argv 0]]
set expdir [file dirname [file normalize [info script]]]
set root [file normalize [file join $expdir .. .. .. .. ..]]
set part xczu7ev-ffvc1156-2-e
set top convolution_tiny_int8_bram
set xdc [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]
set weight [file join $root HW mem_tiny conv_2_weights.mem]
set pkg [file join $root HW src mnist_pkg.sv]
set mem_rtl [file join $expdir conv2_context_memory_bram.sv]
set exp_rtl [file join $expdir convolution_tiny_int8_bram.sv]
foreach p [list $xdc $weight $pkg $mem_rtl $exp_rtl] {
    if {![file exists $p]} {error "missing synthesis input: $p"}
}

file mkdir $out_dir
cd $out_dir
set_param general.maxThreads 1
puts "SYNTH_TOP=$top"
puts "SYNTH_PART=$part"
puts "SYNTH_THREADS=1"
puts "SYNTH_XDC=$xdc"
puts "SYNTH_WEIGHT_MEMORY=$weight"
puts "SYNTH_CONTEXT=DEPTH:700 WORD_WIDTH:64 PAYLOAD_BITS:44800"
puts "SYNTH_SOURCES=$pkg $mem_rtl $exp_rtl"

create_project -in_memory -part $part
read_verilog -sv $pkg
read_verilog -sv $mem_rtl
read_verilog -sv $exp_rtl
read_xdc $xdc

set synth_args [list synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt]
foreach {name value} {
    INPUT_FEATURES 8
    OUTPUT_FEATURES 16
    INPUT_ZERO 123
    WEIGHT_ZERO 131
    OUTPUT_ZERO 147
    INPUT_SCALE_Q32 261778656
    MULTIPLIER_Q32 62865412
} {
    lappend synth_args -generic "$name=$value"
    puts "SYNTH_GENERIC=$name=$value"
}
lappend synth_args -generic "WEIGHTS_PATH=\"$weight\""
puts "SYNTH_GENERIC=WEIGHTS_PATH=\"$weight\""

set start_seconds [clock seconds]
if {[catch {{*}$synth_args} message options]} {
    puts stderr "SYNTHESIS_FAILED: $message"
    puts stderr $options
    exit 1
}
puts "SYNTHESIS_ELAPSED_SECONDS=[expr {[clock seconds]-$start_seconds}]"

report_utilization -file [file join $out_dir utilization.rpt]
report_utilization -hierarchical -file [file join $out_dir utilization_hierarchical.rpt]
report_timing_summary -delay_type max -report_unconstrained -file [file join $out_dir timing_summary.rpt]
report_timing -delay_type max -max_paths 30 -input_pins -path_type full_clock_expanded \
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
puts "SYNTHESIS_COMPLETE"
exit 0
