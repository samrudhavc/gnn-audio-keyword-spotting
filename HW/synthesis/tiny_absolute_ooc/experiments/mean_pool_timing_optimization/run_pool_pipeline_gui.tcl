# Isolated no-wave GUI XSim runner for the two Phase 3B.2 directed tops.
set root [file normalize [file join [file dirname [file normalize [info script]]] ../../../../../]]
if {![info exists env(TINY_POOL_TOP)]} { error "set TINY_POOL_TOP to a directed testbench top" }
if {![info exists env(TINY_POOL_RUN_DIR)]} { error "set TINY_POOL_RUN_DIR to an isolated run directory" }
set top $env(TINY_POOL_TOP)
set run_dir [file normalize $env(TINY_POOL_RUN_DIR)]
set allowed {tb_tiny_bounded_divider_pipelined tb_tiny_bounded_divider_full \
             tb_tiny_mean_pool_pipelined_equiv tb_tiny_mean_pool_fixture_regression \
             tb_tiny_mean_pool_pipelined_stress}
if {[lsearch -exact $allowed $top] < 0} { error "unsupported top '$top'" }
file mkdir $run_dir
set project_dir [file join $run_dir project]
create_project -force mean_pool_pipeline $project_dir -part xczu7ev-ffvc1156-2-e
set exp [file dirname [file normalize [info script]]]
foreach source [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src tiny_mean_pool.sv] \
    [file join $exp tiny_bounded_divider_pipelined.sv] \
    [file join $exp tiny_mean_pool_pipelined.sv]] {
    add_files -fileset sources_1 -norecurse $source
}
add_files -fileset sim_1 -norecurse [file join $exp ${top}.sv]
set_property top $top [get_filesets sim_1]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]
set_property xsim.simulate.log_all_signals false [get_filesets sim_1]
if {$top eq "tb_tiny_bounded_divider_full"} {
    foreach name {CASES TOKEN_COUNT} {
        if {![info exists env(TINY_POOL_$name)]} {error "missing TINY_POOL_$name"}
    }
    set sim_options "-testplusarg CASES=$env(TINY_POOL_CASES) -testplusarg TOKEN_COUNT=$env(TINY_POOL_TOKEN_COUNT)"
    set_property -name xsim.simulate.xsim.more_options -value $sim_options -objects [get_filesets sim_1]
}
if {$top eq "tb_tiny_mean_pool_fixture_regression"} {
    foreach name {DATASET BASE LAYERS POOLS EVENTS SAMPLES CAPTURE} {
        if {![info exists env(TINY_POOL_$name)]} {error "missing TINY_POOL_$name"}
    }
    set sim_options "-testplusarg DATASET=$env(TINY_POOL_DATASET) -testplusarg BASE=$env(TINY_POOL_BASE) -testplusarg LAYERS=$env(TINY_POOL_LAYERS) -testplusarg POOLS=$env(TINY_POOL_POOLS) -testplusarg N=$env(TINY_POOL_EVENTS) -testplusarg S=$env(TINY_POOL_SAMPLES) -testplusarg CAPTURE=$env(TINY_POOL_CAPTURE)"
    set_property -name xsim.simulate.xsim.more_options -value $sim_options -objects [get_filesets sim_1]
}
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
launch_simulation -mode behavioral
restart
run all
close_sim
exit
