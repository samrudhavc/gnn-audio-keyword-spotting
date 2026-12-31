if {[llength $argv] != 2} {error "usage: synth_pipelined_int8.tcl <profile> <result-directory>"}
set profile [lindex $argv 0]
set out_dir [file normalize [lindex $argv 1]]
set expdir [file dirname [file normalize [info script]]]
set root [file normalize [file join $expdir .. .. .. .. ..]]
set part xczu7ev-ffvc1156-2-e
set top convolution_tiny_int8_bram_pipelined
set xdc [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]
set pkg [file join $root HW src mnist_pkg.sv]
set mem_rtl [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized tiny_context_memory_bram_param.sv]
set engine_rtl [file join $expdir convolution_tiny_int8_bram_pipelined.sv]

switch -- $profile {
    conv2 {
        set input_features 8; set output_features 16
        set input_zero 123; set weight_zero 131; set output_zero 147
        set input_scale 261778656; set multiplier 62865412
        set context_depth 700; set context_width 64; set weight_words 32
        set weight [file join $root HW mem_tiny conv_2_weights.mem]
    }
    conv3 {
        set input_features 16; set output_features 32
        set input_zero 147; set weight_zero 114; set output_zero 135
        set input_scale 302987200; set multiplier 45890364
        set context_depth 700; set context_width 128; set weight_words 96
        set weight [file join $root HW mem_tiny conv_3_weights.mem]
    }
    conv4 {
        set input_features 32; set output_features 64
        set input_zero 135; set weight_zero 119; set output_zero 118
        set input_scale 263328320; set multiplier 48936452
        set context_depth 700; set context_width 256; set weight_words 320
        set weight [file join $root HW mem_tiny conv_4_weights.mem]
    }
    default {error "unknown synthesis profile '$profile'"}
}
foreach p [list $xdc $pkg $mem_rtl $engine_rtl $weight] {
    if {![file exists $p]} {error "missing synthesis input: $p"}
}
file mkdir $out_dir
cd $out_dir
set_param general.maxThreads 1
puts "PROFILE=$profile"
puts "TOP=$top"
puts "PART=$part"
puts "THREADS=1"
puts "CLOCK_XDC=$xdc"
puts "WEIGHT_FILE=$weight"
puts "CONTEXT=$context_depth x $context_width bits = [expr {$context_depth*$context_width}] payload bits"
puts "WEIGHT_DIMENSIONS=$output_features x [expr {$input_features/8+1}] 64-bit words = $weight_words words"
puts "ACCUMULATOR_BITS=40 PRODUCT_REQUANT_BITS=72"
puts "GENERIC INPUT_FEATURES=$input_features OUTPUT_FEATURES=$output_features"
puts "GENERIC INPUT_ZERO=$input_zero WEIGHT_ZERO=$weight_zero OUTPUT_ZERO=$output_zero"
puts "GENERIC INPUT_SCALE_Q32=$input_scale MULTIPLIER_Q32=$multiplier CONTEXT_DEPTH=$context_depth"
puts "SOURCE_ALLOWLIST=$pkg $mem_rtl $engine_rtl"

create_project -in_memory -part $part
read_verilog -sv $pkg
read_verilog -sv $mem_rtl
read_verilog -sv $engine_rtl
read_xdc $xdc
set synth_args [list synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt]
foreach {name value} [list INPUT_FEATURES $input_features OUTPUT_FEATURES $output_features INPUT_ZERO $input_zero WEIGHT_ZERO $weight_zero OUTPUT_ZERO $output_zero INPUT_SCALE_Q32 $input_scale MULTIPLIER_Q32 $multiplier CONTEXT_DEPTH $context_depth] {
    lappend synth_args -generic "$name=$value"
}
lappend synth_args -generic "WEIGHTS_PATH=\"$weight\""
puts "SYNTHESIS_COMMAND=$synth_args"
set start_ms [clock milliseconds]
if {[catch {{*}$synth_args} message options]} {
    puts stderr "SYNTHESIS_FAILED: $message"
    puts stderr $options
    exit 1
}
set synth_seconds [expr {([clock milliseconds]-$start_ms)/1000.0}]
puts "SYNTH_DESIGN_ELAPSED_SECONDS=$synth_seconds"
set dcp [file join $out_dir pipelined_${profile}_synth.dcp]
write_checkpoint -force $dcp
puts "CHECKPOINT=$dcp"

report_utilization -file [file join $out_dir utilization.rpt]
report_utilization -hierarchical -file [file join $out_dir utilization_hierarchical.rpt]
report_timing_summary -delay_type max -report_unconstrained -file [file join $out_dir timing_summary_setup.rpt]
report_timing_summary -delay_type min -report_unconstrained -file [file join $out_dir timing_summary_hold.rpt]
report_timing -delay_type max -max_paths 50 -input_pins -path_type full_clock_expanded -file [file join $out_dir critical_paths_setup.rpt]
report_timing -delay_type min -max_paths 50 -input_pins -path_type full_clock_expanded -file [file join $out_dir critical_paths_hold.rpt]
report_clocks -file [file join $out_dir clocks.rpt]
if {[catch {check_timing -verbose -file [file join $out_dir check_timing.rpt]} message]} {puts "CHECK_TIMING_REPORT_UNAVAILABLE=$message"}
if {[catch {report_ram_utilization -file [file join $out_dir ram_utilization.rpt]} message]} {puts "RAM_REPORT_UNAVAILABLE=$message"}
if {[catch {report_drc -file [file join $out_dir drc.rpt]} message]} {puts "DRC_REPORT_UNAVAILABLE=$message"}
if {[catch {report_design_analysis -logic_level_distribution -file [file join $out_dir logic_levels.rpt]} message]} {puts "LOGIC_LEVEL_REPORT_UNAVAILABLE=$message"}
puts "SYNTHESIS_COMPLETE profile=$profile checkpoint=$dcp"
exit 0
