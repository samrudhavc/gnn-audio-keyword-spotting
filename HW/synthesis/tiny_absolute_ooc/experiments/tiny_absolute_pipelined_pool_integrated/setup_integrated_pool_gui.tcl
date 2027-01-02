# Isolated Phase 3B.5 GUI/XSim setup. All paths are rooted at the repository.
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir ../../../../..]]
foreach name {TINY_POOL_RUN_DIR TINY_POOL_MODE} {
    if {![info exists env($name)]} {error "missing environment variable $name"}
}
set run_dir [file normalize $env(TINY_POOL_RUN_DIR)]
file mkdir $run_dir
set project_dir [file join $run_dir project]
create_project -force tiny_absolute_pipelined_pool $project_dir -part xczu7ev-ffvc1156-2-e

set rtl_files [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src edges_gen_tiny.sv] \
    [file join $root HW src feature_gen_tiny_absolute.sv] \
    [file join $root HW src generate_graph_tiny_absolute.sv] \
    [file join $root HW src vector_multiplication_tiny.sv] \
    [file join $root HW src convolution_tiny_conv1.sv] \
    [file join $root HW src tiny_graph_conv1_absolute.sv] \
    [file join $root HW src convolution_tiny_int8.sv] \
    [file join $root HW src tiny_graph_conv2_absolute.sv] \
    [file join $root HW src tiny_graph_conv3_absolute.sv] \
    [file join $root HW src tiny_graph_conv4_absolute.sv] \
    [file join $root HW src tiny_mean_pool.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized tiny_context_memory_bram_param.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments int8_timing_optimization convolution_tiny_int8_bram_pipelined.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments mean_pool_timing_optimization tiny_bounded_divider_pipelined.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments mean_pool_timing_optimization tiny_mean_pool_pipelined.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments tiny_absolute_pipelined_integrated tiny_graph_pool_absolute_pipelined.sv] \
    [file join $script_dir tiny_graph_pool_absolute_pipelined_pool.sv]]
foreach f $rtl_files {
    if {![file exists $f]} {error "missing RTL dependency: $f"}
    add_files -fileset sources_1 -norecurse $f
}
foreach f [list \
    [file join $script_dir tb_tiny_graph_pool_absolute_pipelined_pool.sv] \
    [file join $script_dir tb_tiny_graph_pool_absolute_pipelined_pool_flow_reset.sv] \
    [file join $script_dir tb_pool_reset_phases.sv]] {
    if {![file exists $f]} {error "missing testbench: $f"}
    add_files -fileset sim_1 -norecurse $f
}

set simfs [get_filesets sim_1]
set_property xsim.elaborate.mt_level off $simfs
set_property xsim.elaborate.xelab.more_options {} $simfs
set_property xsim.simulate.log_all_signals false $simfs
set_property xsim.simulate.custom_tcl [file join $script_dir no_wave.tcl] $simfs
set_property generic [list \
    "W1=[file normalize [file join $root HW mem_tiny conv_1_weights.mem]]" \
    "W2=[file normalize [file join $root HW mem_tiny conv_2_weights.mem]]" \
    "W3=[file normalize [file join $root HW mem_tiny conv_3_weights.mem]]" \
    "W4=[file normalize [file join $root HW mem_tiny conv_4_weights.mem]]"] $simfs

if {$env(TINY_POOL_MODE) eq "fixture"} {
    set dataset $env(TINY_POOL_DATASET)
    set n $env(TINY_POOL_EVENTS)
    set samples $env(TINY_POOL_SAMPLES)
    set capture [file normalize $env(TINY_POOL_CAPTURE)]
    set base [file normalize [file join $root HW verification tiny_absolute_graph $dataset]]
    set layers [file normalize [file join $root HW verification tiny_absolute_layers $dataset]]
    set pools [file normalize [file join $root HW verification tiny_absolute_pool $dataset]]
    set_property top tb_tiny_graph_pool_absolute_pipelined_pool $simfs
    set options [list -testplusarg "DATASET=$dataset" -testplusarg "BASE=$base" \
        -testplusarg "REFS=$layers" -testplusarg "POOL=$pools" \
        -testplusarg "N=$n" -testplusarg "S=$samples" -testplusarg "OUT=$capture"]
    set_property -name xsim.simulate.xsim.more_options -value [join $options " "] -objects $simfs
} elseif {$env(TINY_POOL_MODE) eq "flow_reset"} {
    set_property top tb_tiny_graph_pool_absolute_pipelined_pool_flow_reset $simfs
    set_property -name xsim.simulate.xsim.more_options -value {} -objects $simfs
} elseif {$env(TINY_POOL_MODE) eq "pool_reset_phases"} {
    set_property top tb_pool_reset_phases $simfs
    set_property -name xsim.simulate.xsim.more_options -value {} -objects $simfs
} else {
    error "unsupported TINY_POOL_MODE=$env(TINY_POOL_MODE)"
}
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Phase 3B.5 isolated XSim project: $project_dir"
launch_simulation -mode behavioral
restart
run all
close_sim
exit
