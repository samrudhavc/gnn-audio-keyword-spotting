# Isolated manual GUI/XSim setup for Phase 3C.2 directed tests.
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir ../../../../..]]
set phase3c2_script_dir $script_dir
set phase3c2_repo_root $root
set project_dir [file join $script_dir results gui_project]
file mkdir [file join $script_dir results]
if {[file exists [file join $project_dir phase3c2_absolute_feature.xpr]]} {
    open_project [file join $project_dir phase3c2_absolute_feature.xpr]
} else {
    create_project phase3c2_absolute_feature $project_dir -part xczu7ev-ffvc1156-2-e
}

set rtl_sources [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src feature_gen_tiny_absolute.sv] \
    [file join $script_dir tiny_absolute_mean_reciprocal.sv] \
    [file join $script_dir tiny_absolute_q16_normalization.sv] \
    [file join $script_dir feature_gen_tiny_absolute_pipelined.sv]]
set tb_sources [list \
    [file join $script_dir tb_tiny_absolute_mean_reciprocal.sv] \
    [file join $script_dir tb_tiny_absolute_q16_normalization.sv] \
    [file join $script_dir tb_feature_gen_tiny_absolute_pipelined_equiv.sv]]
foreach f $rtl_sources {
    if {![file exists $f]} { error "Missing RTL dependency $f" }
    if {[llength [get_files -quiet $f]] == 0} { add_files -fileset sources_1 -norecurse $f }
}
# Remove the edge generator if it was carried over from an earlier project
# setup; the feature-generator testbench supplies edge vectors directly.
set obsolete_edge_source [get_files -quiet [file join $root HW src edges_gen_tiny.sv]]
if {[llength $obsolete_edge_source] > 0} {
    remove_files -fileset sources_1 $obsolete_edge_source
}
foreach f $tb_sources {
    if {![file exists $f]} { error "Missing testbench $f" }
    if {[llength [get_files -quiet $f]] == 0} { add_files -fileset sim_1 -norecurse $f }
}
set_property top tb_tiny_absolute_mean_reciprocal [get_filesets sim_1]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]
set_property xsim.simulate.log_all_signals false [get_filesets sim_1]
set_property xsim.simulate.runtime all [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

proc phase3c2_configure {top result_name fixture_file count} {
    global phase3c2_script_dir
    set simfs [get_filesets sim_1]
    set run_dir [file join $phase3c2_script_dir results $result_name]
    file mkdir $run_dir
    set_property top $top $simfs
    # XSim's SystemVerilog %s plusarg path is truncated for long checkout paths.
    # A short, run-unique /tmp symlink keeps the immutable fixture in place.
    set short_dir [file join /tmp "p3c2_[pid]_${result_name}"]
    file mkdir $short_dir
    set short_fixture [file join $short_dir fixture]
    if {![file exists $short_fixture]} {
        file link -symbolic $short_fixture [file normalize $fixture_file]
    }
    if {$top eq "tb_feature_gen_tiny_absolute_pipelined_equiv"} {
        set options [list -testplusarg "DIR=$short_fixture"]
    } else {
        set options [list -testplusarg "FIXTURE=$short_fixture" -testplusarg "N=$count"]
    }
    set_property -name xsim.simulate.xsim.more_options -value [join $options " "] -objects $simfs
    set_property xsim.elaborate.mt_level off $simfs
    set_property xsim.elaborate.xelab.more_options {} $simfs
    update_compile_order -fileset sim_1
    puts "Phase3C.2 configured top=$top result_dir=$run_dir"
    puts "Launch with: launch_simulation -mode behavioral; run all; close_sim"
}

puts "Phase3C.2 isolated project ready: [file normalize [file join $project_dir phase3c2_absolute_feature.xpr]]"
puts "No simulation starts automatically; configure one top, launch, run all, close_sim, then configure the next top."
