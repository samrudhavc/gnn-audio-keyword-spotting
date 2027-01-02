set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir setup_phase3c3_gui.tcl]
set root [file normalize [file join $script_dir ../../../../../../]]
set result_dir [file join $script_dir results]
set tmpdir [file normalize [file join $result_dir tmp [pid]]]
file mkdir $tmpdir
set fixture_root [file normalize [file join $root HW verification tiny_absolute_graph]]

proc p3c3_run {top options marker {evidence_name ""}} {
    global script_dir result_dir
    if {$evidence_name eq ""} {set evidence_name $marker}
    set simfs [get_filesets sim_1]
    set_property top $top $simfs
    set_property xsim.elaborate.mt_level off $simfs
    set_property xsim.elaborate.xelab.more_options {} $simfs
    set_property -name xsim.simulate.xsim.more_options -value [join $options " "] -objects $simfs
    update_compile_order -fileset sim_1
    puts "PHASE3C3_BEGIN $top"
    launch_simulation -mode behavioral
    run all
    set sim_log [file join $result_dir gui_project phase3c3_absolute_feature.sim sim_1 behav xsim simulate.log]
    if {![file exists $sim_log]} {close_sim; error "XSim log missing for $marker"}
    set fd [open $sim_log r]; set contents [read $fd]; close $fd
    set saved_log [file join $result_dir "xsim_${evidence_name}.log"]
    file copy -force $sim_log $saved_log
    if {[string first $marker $contents] < 0} {close_sim; error "PASS marker '$marker' absent in $saved_log"}
    close_sim
    puts "PHASE3C3_END $evidence_name"
}

set mean_dir [file join $tmpdir mean]
file mkdir $mean_dir
set mean_fixture [file join $mean_dir cases.mem]
file link -symbolic $mean_fixture [file normalize [file join $script_dir fixtures mean_phase3c3_cases.mem]]
p3c3_run tb_phase3c3_mean_full [list -testplusarg "FIXTURE=$mean_fixture" -testplusarg "N=101029"] PHASE3C3_MEAN_PASS
p3c3_run tb_phase3c3_norm_exhaustive {} PHASE3C3_NORM_EXHAUSTIVE_PASS
p3c3_run tb_phase3c3_arithmetic_stress {} PHASE3C3_STRESS_PASS

set datasets [list [list directed 32] [list random 4671] [list sample_0 11273] [list sample_1 9386] [list sample_2 10424]]
foreach item $datasets {
    lassign $item name count
    set source_dir [file join $fixture_root $name]
    set short_dir [file join $tmpdir $name]
    file mkdir $short_dir
    set short_fixture [file join $short_dir fixture]
    if {![file exists $short_fixture]} {file link -symbolic $short_fixture [file normalize $source_dir]}
    set short_capture [file join $short_dir optimized.mem]
    set persistent_capture [file join $result_dir feature_captures ${name}_optimized.mem]
    p3c3_run tb_phase3c3_feature_fixture \
        [list -testplusarg "DIR=$short_fixture" -testplusarg "N=$count" -testplusarg "OUT=$short_capture"] \
        PHASE3C3_FEATURE_PASS "feature_$name"
    file copy -force $short_capture $persistent_capture
}

set directed_dir [file join $fixture_root directed]
set short_directed [file join $tmpdir directed_reset]
file mkdir $short_directed
set directed_link [file join $short_directed fixture]
if {![file exists $directed_link]} {file link -symbolic $directed_link [file normalize $directed_dir]}
p3c3_run tb_feature_gen_tiny_absolute_pipelined_equiv \
    [list -testplusarg "DIR=$directed_link"] FEATURE_PIPELINE_EQUIV_PASS
p3c3_run tb_phase3c3_recovery_latency {} PHASE3C3_RECOVERY_LATENCY_PASS
puts "PHASE3C3_ALL_RUNS_RETURNED"
exit
