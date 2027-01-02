set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir ../../../../../../]]
set result_dir [file join $script_dir results]
file mkdir $result_dir
set project_dir [file join $result_dir gui_project]
if {[file exists [file join $project_dir phase3c3_absolute_feature.xpr]]} {
    open_project [file join $project_dir phase3c3_absolute_feature.xpr]
} else {
    create_project phase3c3_absolute_feature $project_dir -part xczu7ev-ffvc1156-2-e
}
set rtl_files [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src feature_gen_tiny_absolute.sv] \
    [file join $script_dir .. tiny_absolute_mean_reciprocal.sv] \
    [file join $script_dir .. tiny_absolute_q16_normalization.sv] \
    [file join $script_dir .. feature_gen_tiny_absolute_pipelined.sv]]
set tb_files [list \
    [file join $script_dir tb_phase3c3_mean_full.sv] \
    [file join $script_dir tb_phase3c3_norm_exhaustive.sv] \
    [file join $script_dir tb_phase3c3_arithmetic_stress.sv] \
    [file join $script_dir tb_phase3c3_feature_fixture.sv] \
    [file join $script_dir tb_phase3c3_recovery_latency.sv] \
    [file join $script_dir .. tb_feature_gen_tiny_absolute_pipelined_equiv.sv]]
foreach f $rtl_files {
    if {![file exists $f]} {error "Missing RTL dependency: $f"}
    if {[llength [get_files -quiet $f]] == 0} {add_files -fileset sources_1 -norecurse $f}
}
foreach f $tb_files {
    if {![file exists $f]} {error "Missing testbench: $f"}
    if {[llength [get_files -quiet $f]] == 0} {add_files -fileset sim_1 -norecurse $f}
}
set simfs [get_filesets sim_1]
set_property xsim.elaborate.mt_level off $simfs
set_property xsim.elaborate.xelab.more_options {} $simfs
set_property xsim.simulate.custom_tcl [file join $script_dir no_wave.tcl] $simfs
set_property xsim.simulate.log_all_signals false $simfs
set_property xsim.simulate.runtime all $simfs
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "PHASE3C3_PROJECT_READY [file normalize [file join $project_dir phase3c3_absolute_feature.xpr]]"
