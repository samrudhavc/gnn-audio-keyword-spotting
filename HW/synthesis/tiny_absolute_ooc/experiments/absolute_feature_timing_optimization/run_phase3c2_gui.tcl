set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir setup_phase3c2_gui.tcl]
set root $phase3c2_repo_root
set fx [file join $script_dir fixtures]
set directed [file join $root HW verification tiny_absolute_graph directed]

proc phase3c2_run {top result_name fixture count} {
    global phase3c2_script_dir
    set run_dir [file join $phase3c2_script_dir results $result_name]
    file mkdir $run_dir
    phase3c2_configure $top $result_name $fixture $count
    launch_simulation -mode behavioral
    puts "PHASE3C2_RUN_BEGIN top=$top result=$result_name"
    run all
    close_sim
}

phase3c2_run tb_tiny_absolute_mean_reciprocal mean_reciprocal \
    [file join $fx mean_reciprocal_cases.mem] 11847
phase3c2_run tb_tiny_absolute_q16_normalization q16_normalization \
    [file join $fx q16_normalization_cases.mem] 1594
phase3c2_run tb_feature_gen_tiny_absolute_pipelined_equiv feature_equivalence \
    $directed 32
puts "PHASE3C2_ALL_DIRECTED_RUNS_RETURNED"
exit
