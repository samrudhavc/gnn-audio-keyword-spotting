set part xczu7ev-ffvc1156-2-e
set top tiny_graph_pool_absolute_pipelined_pool
set out_dir [file normalize [lindex $argv 0]]
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir ../../../../..]]
set xdc_file [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]
set sources [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src edges_gen_tiny.sv] \
    [file join $root HW src feature_gen_tiny_absolute.sv] \
    [file join $root HW src generate_graph_tiny_absolute.sv] \
    [file join $root HW src vector_multiplication_tiny.sv] \
    [file join $root HW src convolution_tiny_conv1.sv] \
    [file join $root HW src tiny_graph_conv1_absolute.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized tiny_context_memory_bram_param.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments int8_timing_optimization convolution_tiny_int8_bram_pipelined.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments mean_pool_timing_optimization tiny_bounded_divider_pipelined.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments mean_pool_timing_optimization tiny_mean_pool_pipelined.sv] \
    [file join $script_dir tiny_graph_pool_absolute_pipelined_pool.sv]]
set weights [list \
    [file normalize [file join $root HW mem_tiny conv_1_weights.mem]] \
    [file normalize [file join $root HW mem_tiny conv_2_weights.mem]] \
    [file normalize [file join $root HW mem_tiny conv_3_weights.mem]] \
    [file normalize [file join $root HW mem_tiny conv_4_weights.mem]]]
foreach p [concat $sources $weights [list $xdc_file]] {
    if {![file isfile $p]} { error "required synthesis input missing: $p" }
}
file mkdir $out_dir
cd $out_dir
set_param general.maxThreads 1
create_project -in_memory -part $part
foreach source $sources { read_verilog -sv $source }
read_xdc $xdc_file
puts "SYNTH_TOP=$top"
puts "SYNTH_PART=$part"
puts "SYNTH_THREADS=1"
puts "SYNTH_CLOCK_NS=10.000"
puts "SYNTH_HIERARCHY=rebuilt"
puts "SYNTH_MAX_EVENTS=16384"
puts "SYNTH_POOL=CHANNELS64_COUNT_WIDTH15_SUM_WIDTH22"
puts "SYNTH_CONV2=INPUT8_OUTPUT16_CONTEXT700x64_ZP123_131_147_SCALE261778656_MULT62865412"
puts "SYNTH_CONV3=INPUT16_OUTPUT32_CONTEXT700x128_ZP147_114_135_SCALE302987200_MULT45890364"
puts "SYNTH_CONV4=INPUT32_OUTPUT64_CONTEXT700x256_ZP135_119_118_SCALE263328320_MULT48936452"
foreach source $sources { puts "SYNTH_SOURCE=$source" }
foreach weight $weights { puts "SYNTH_WEIGHT=$weight" }
set synth_args [list synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt]
lappend synth_args -generic MAX_EVENTS=16384
foreach index {1 2 3 4} weight $weights {
    lappend synth_args -generic "CONV${index}_WEIGHTS=\"$weight\""
}
set started [clock seconds]
if {[catch {{*}$synth_args} message options]} {
    puts stderr "SYNTH_DESIGN_FAILED: $message"
    puts stderr $options
    exit 1
}
puts "SYNTH_DESIGN_SECONDS=[expr {[clock seconds]-$started}]"
set checkpoint [file join $out_dir tiny_graph_pool_absolute_pipelined_pool_synth.dcp]
write_checkpoint -force $checkpoint
puts "CHECKPOINT_SAVED=$checkpoint"
puts "SYNTHESIS_CHECKPOINT_COMPLETE"
exit 0
