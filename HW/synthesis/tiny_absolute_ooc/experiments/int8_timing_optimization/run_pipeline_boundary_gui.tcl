# Run one generated arithmetic-boundary profile.
# Invoke: vivado -mode gui -source this_file -tclargs {2|3|4}
set exp_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $exp_dir ../../../../..]]
if {![info exists ::env(TMPDIR)]} {error "Set TMPDIR to writable scratch"}
set scratch [file normalize $::env(TMPDIR)]
set layer [lindex $argv 0]
if {$layer ni {2 3 4}} {error "Layer must be 2, 3, or 4"}
set data [file join $exp_dir fixtures arithmetic_boundary conv$layer]
set weight [file join $data weights.mem]
set run_id [clock format [clock seconds] -format %Y%m%d_%H%M%S]
set proj [file join $scratch boundary_L${layer}_${run_id}]
create_project Boundary_L$layer $proj -part xczu7ev-ffvc1156-2-e
set_property target_language Verilog [current_project]
add_files -fileset sources_1 -norecurse [list \
 [file join $root HW src mnist_pkg.sv] \
 [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized tiny_context_memory_bram_param.sv] \
 [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized convolution_tiny_int8_bram_generalized.sv] \
 [file join $exp_dir convolution_tiny_int8_bram_pipelined.sv] \
 [file join $exp_dir tb_int8_bram_pipelined_boundary.sv]]
set_property top tb_pipeline_boundary [get_filesets sim_1]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]
set_property xsim.simulate.custom_tcl [file join $exp_dir no_wave.tcl] [get_filesets sim_1]
set_property xsim.simulate.log_all_signals false [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
set_property generic [list LAYER=$layer CAPACITY=32 "WEIGHTS_PATH=\"$weight\""] [get_filesets sim_1]
set_property -name xsim.simulate.xsim.more_options -value "-testplusarg DATA=$data -testplusarg N=23" -objects [get_filesets sim_1]
launch_simulation -mode behavioral
restart
run all
close_sim
set simlog [file join $proj Boundary_L${layer}.sim sim_1 behav xsim simulate.log]
set fd [open $simlog r]; set report [read $fd]; close $fd
if {![regexp {PIPE_BOUNDARY .*errors=0} $report] || [regexp {Fatal:|errors=[1-9][0-9]*} $report]} {error "Boundary test failed; inspect $simlog"}
set results [file join $exp_dir results verification arithmetic_boundary]
file mkdir $results
file copy -force $simlog [file join $results conv${layer}.log]
close_project
exit
