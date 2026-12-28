# Single integrated Tiny graph-to-pooling OOC synthesis. Invoked only by
# run_integrated_ooc.sh, which sets the output path and resource safeguards.
set part xczu7ev-ffvc1156-2-e
set top tiny_graph_pool_absolute_bram
set out_dir [file normalize [lindex $argv 0]]
set root [file normalize [file join [file dirname [file normalize [info script]]] ../../../../..]]
set xdc_file [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]

if {![file isdirectory $out_dir]} { error "missing output directory: $out_dir" }
if {![file exists $xdc_file]} { error "missing clock constraint: $xdc_file" }

set sources [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src edges_gen_tiny.sv] \
    [file join $root HW src feature_gen_tiny_absolute.sv] \
    [file join $root HW src generate_graph_tiny_absolute.sv] \
    [file join $root HW src vector_multiplication_tiny.sv] \
    [file join $root HW src convolution_tiny_conv1.sv] \
    [file join $root HW src tiny_graph_conv1_absolute.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized tiny_context_memory_bram_param.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized convolution_tiny_int8_bram_generalized.sv] \
    [file join $root HW src tiny_mean_pool.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments tiny_absolute_bram_integrated tiny_graph_pool_absolute_bram.sv]]

set weights [list \
    [file normalize [file join $root HW mem_tiny conv_1_weights.mem]] \
    [file normalize [file join $root HW mem_tiny conv_2_weights.mem]] \
    [file normalize [file join $root HW mem_tiny conv_3_weights.mem]] \
    [file normalize [file join $root HW mem_tiny conv_4_weights.mem]]]
foreach source $sources {
    if {![file exists $source]} { error "missing RTL dependency: $source" }
}
foreach weight $weights {
    if {![file exists $weight]} { error "missing trained weight memory: $weight" }
}

cd $out_dir
set_param general.maxThreads 1
create_project -in_memory -part $part
foreach source $sources { read_verilog -sv $source }
read_xdc $xdc_file

puts "INTEGRATED_OOC_TOP=$top"
puts "INTEGRATED_OOC_PART=$part"
puts "INTEGRATED_OOC_THREADS=1"
puts "INTEGRATED_OOC_CLOCK_NS=10.000"
puts "INTEGRATED_OOC_XDC=$xdc_file"
puts "INTEGRATED_OOC_ROOT=$root"
foreach source $sources { puts "INTEGRATED_OOC_SOURCE=$source" }
foreach weight $weights { puts "INTEGRATED_OOC_WEIGHT=$weight" }
puts "INTEGRATED_OOC_GENERIC=MAX_EVENTS=16384"

set start_time [clock seconds]
set synth_args [list synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt]
lappend synth_args -generic MAX_EVENTS=16384
foreach index {1 2 3 4} weight $weights {
    lappend synth_args -generic "CONV${index}_WEIGHTS=\"$weight\""
}
if {[catch {{*}$synth_args} message options]} {
    puts stderr "INTEGRATED_SYNTHESIS_FAILED: $message"
    puts stderr $options
    exit 1
}
puts "SYNTHESIS_ELAPSED_SECONDS=[expr {[clock seconds] - $start_time}]"

report_utilization -hierarchical -file [file join $out_dir utilization_hierarchical.rpt]
report_utilization -file [file join $out_dir utilization.rpt]
report_timing_summary -delay_type max -report_unconstrained \
    -file [file join $out_dir timing_summary.rpt]
report_timing -delay_type max -max_paths 100 -nworst 3 -path_type full_clock_expanded \
    -input_pins -nets -file [file join $out_dir critical_paths.rpt]
if {[catch {report_ram_utilization -file [file join $out_dir ram_utilization.rpt]} message]} {
    puts "RAM_REPORT_UNAVAILABLE: $message"
}
if {[catch {report_drc -file [file join $out_dir drc.rpt]} message]} {
    puts "DRC_REPORT_UNAVAILABLE: $message"
}
puts "SYNTHESIS_COMPLETE"
exit 0
