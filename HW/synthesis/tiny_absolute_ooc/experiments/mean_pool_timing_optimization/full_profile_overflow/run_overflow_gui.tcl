set here [file dirname [file normalize [info script]]]
set root [file normalize [file join $here ../../../../../../]]
set run_dir [file normalize [file join $here results run_full_profile_overflow]]
file mkdir $run_dir
set project_dir [file join $run_dir project]
create_project -force pool_full_profile_overflow $project_dir -part xczu7ev-ffvc1156-2-e
foreach source [list \
    [file join $root HW src tiny_mean_pool.sv] \
    [file join $here .. tiny_bounded_divider_pipelined.sv] \
    [file join $here .. tiny_mean_pool_pipelined.sv] \
    [file join $here tb_tiny_mean_pool_full_overflow.sv]] {
    add_files -fileset sources_1 -norecurse $source
}
set_property top tb_tiny_mean_pool_full_overflow [get_filesets sim_1]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]
set_property xsim.simulate.log_all_signals false [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
launch_simulation -mode behavioral
restart
run all
close_sim
exit
