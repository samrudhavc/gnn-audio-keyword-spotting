# Resource-conscious out-of-context synthesis framework.
# Explicit allowlist contains reviewed standalone datapath modules only.

set part xczu7ev-ffvc1156-2-e
set top [lindex $argv 0]
set out_dir [lindex $argv 1]
set xdc_arg [lindex $argv 2]
set profile [lindex $argv 3]
if {$top eq "" || $out_dir eq ""} {
    puts stderr "usage: synth_ooc.tcl <top> <output-directory>"
    exit 2
}

set root [file normalize [file join [file dirname [file normalize [info script]]] .. .. ..]]
if {$xdc_arg eq ""} {
    set xdc_file [file join [file dirname [file normalize [info script]]] clock_10ns.xdc]
} elseif {[file pathtype $xdc_arg] eq "absolute"} {
    set xdc_file [file normalize $xdc_arg]
} else {
    set xdc_file [file normalize [file join $root $xdc_arg]]
}
if {![file exists $xdc_file]} {
    puts stderr "missing XDC constraint file: $xdc_file"
    exit 2
}
set source_map [dict create \
    edges_gen_tiny [list \
        [file join $root HW src mnist_pkg.sv] \
        [file join $root HW src edges_gen_tiny.sv]] \
    feature_gen_tiny_absolute [list \
        [file join $root HW src mnist_pkg.sv] \
        [file join $root HW src feature_gen_tiny_absolute.sv]] \
    generate_graph_tiny_absolute [list \
        [file join $root HW src mnist_pkg.sv] \
        [file join $root HW src edges_gen_tiny.sv] \
        [file join $root HW src feature_gen_tiny_absolute.sv] \
        [file join $root HW src generate_graph_tiny_absolute.sv]] \
    vector_multiplication_tiny [list \
        [file join $root HW src vector_multiplication_tiny.sv]] \
    convolution_tiny_conv1 [list \
        [file join $root HW src mnist_pkg.sv] \
        [file join $root HW src vector_multiplication_tiny.sv] \
        [file join $root HW src convolution_tiny_conv1.sv]] \
    convolution_tiny_int8 [list \
        [file join $root HW src mnist_pkg.sv] \
        [file join $root HW src convolution_tiny_int8.sv]]]
if {![dict exists $source_map $top]} {
    puts stderr "top '$top' is not in the reviewed OOC allowlist"
    exit 2
}

file mkdir $out_dir
set out_dir [file normalize $out_dir]
cd $out_dir
set_param general.maxThreads 1
create_project -in_memory -part $part

foreach source [dict get $source_map $top] {
    if {![file exists $source]} {
        puts stderr "missing RTL dependency: $source"
        exit 2
    }
    read_verilog -sv $source
}
read_xdc $xdc_file

puts "OOC_TOP=$top"
puts "OOC_PART=$part"
puts "OOC_THREADS=1"
puts "OOC_CLOCK_NS=10.000"
puts "OOC_XDC=$xdc_file"
puts "OOC_SOURCES=[dict get $source_map $top]"
set start_time [clock seconds]
set synth_args [list synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt]
if {$top eq "convolution_tiny_conv1"} {
    set weight_file [file normalize [file join $root HW mem_tiny conv_1_weights.mem]]
    if {![file exists $weight_file]} {
        puts stderr "missing verified Conv1 weight memory: $weight_file"
        exit 2
    }
    # Preserve the SystemVerilog string parameter's quotes through Vivado's
    # -generic parser. This is the actual checkpoint-derived Tiny memory.
    lappend synth_args -generic "WEIGHTS_PATH=\"$weight_file\""
    puts "OOC_GENERIC=WEIGHTS_PATH=\"$weight_file\""
} elseif {$top eq "convolution_tiny_int8"} {
    # Profiles make this shared RTL top reproducible for each Tiny INT8 layer.
    # Only Conv2 is enabled in this phase; later profiles require review.
    switch -- $profile {
        conv2 {
            set weight_file [file normalize [file join $root HW mem_tiny conv_2_weights.mem]]
            set profile_parameters [list \
                INPUT_FEATURES 8 OUTPUT_FEATURES 16 \
                INPUT_ZERO 123 WEIGHT_ZERO 131 OUTPUT_ZERO 147 \
                INPUT_SCALE_Q32 261778656 MULTIPLIER_Q32 62865412]
        }
        default {
            puts stderr "unsupported convolution_tiny_int8 profile '$profile'; only conv2 is enabled"
            exit 2
        }
    }
    if {![file exists $weight_file]} {
        puts stderr "missing Conv2 weight memory: $weight_file"
        exit 2
    }
    foreach {name value} $profile_parameters {
        lappend synth_args -generic "$name=$value"
        puts "OOC_GENERIC=$name=$value"
    }
    lappend synth_args -generic "WEIGHTS_PATH=\"$weight_file\""
    puts "OOC_GENERIC=WEIGHTS_PATH=\"$weight_file\""
}
if {[catch {{*}$synth_args} message options]} {
    puts stderr "SYNTHESIS_FAILED: $message"
    puts stderr $options
    exit 1
}
puts "SYNTHESIS_ELAPSED_SECONDS=[expr {[clock seconds] - $start_time}]"

report_utilization -hierarchical -file [file join $out_dir utilization.rpt]
report_timing_summary -delay_type max -report_unconstrained \
    -file [file join $out_dir timing_summary.rpt]
if {[catch {report_ram_utilization -file [file join $out_dir ram_utilization.rpt]} message]} {
    puts "RAM_REPORT_UNAVAILABLE: $message"
}
if {[catch {report_drc -file [file join $out_dir drc.rpt]} message]} {
    puts "DRC_REPORT_UNAVAILABLE: $message"
}
puts "SYNTHESIS_COMPLETE"
exit 0
