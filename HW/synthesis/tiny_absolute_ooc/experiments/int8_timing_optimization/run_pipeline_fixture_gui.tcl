# Run one fixture/profile pair per Vivado process to bound GUI memory use.
# Invoke: vivado -mode gui -source this_file -tclargs {2|3|4} {directed|random|sample_0|sample_1|sample_2}
set exp_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $exp_dir ../../../../..]]
if {![info exists ::env(TMPDIR)]} {error "Set TMPDIR to a writable scratch directory before launching Vivado"}
set scratch [file normalize $::env(TMPDIR)]
set layer [lindex $argv 0]
set dataset [lindex $argv 1]
if {$layer ni {2 3 4} || $dataset ni {directed random sample_0 sample_1 sample_2}} {error "Invalid layer or fixture"}
array set counts {directed 32 random 4671 sample_0 11273 sample_1 9386 sample_2 10424}
set n $counts($dataset)
set run_id [clock format [clock seconds] -format %Y%m%d_%H%M%S]
set proj [file join $scratch pipeline_${run_id}_L${layer}_${dataset}]
create_project Pipeline_L${layer}_${dataset} $proj -part xczu7ev-ffvc1156-2-e
set_property target_language Verilog [current_project]
add_files -fileset sources_1 -norecurse [list \
 [file join $root HW src mnist_pkg.sv] \
 [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized tiny_context_memory_bram_param.sv] \
 [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized convolution_tiny_int8_bram_generalized.sv] \
 [file join $exp_dir convolution_tiny_int8_bram_pipelined.sv] \
 [file join $exp_dir tb_int8_bram_pipelined_full_equiv.sv]]
set_property top tb_int8_bram_pipelined_equiv [get_filesets sim_1]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]
set_property xsim.simulate.custom_tcl [file join $exp_dir no_wave.tcl] [get_filesets sim_1]
set_property xsim.simulate.log_all_signals false [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
set weight [file join $root HW mem_tiny conv_${layer}_weights.mem]
set_property generic [list LAYER=$layer CAPACITY=12000 "WEIGHTS_PATH=\"$weight\""] [get_filesets sim_1]
set base [file join $root HW verification tiny_absolute_graph $dataset]
set refs [file join $root HW verification tiny_absolute_layers $dataset]
set_property -name xsim.simulate.xsim.more_options -value "-testplusarg BASE=$base -testplusarg REFS=$refs -testplusarg N=$n" -objects [get_filesets sim_1]
launch_simulation -mode behavioral
restart
run all
close_sim
set simlog [file join $proj Pipeline_L${layer}_${dataset}.sim sim_1 behav xsim simulate.log]
set fd [open $simlog r]; set report [read $fd]; close $fd
if {![regexp {PIPE_EQ .*errors=0} $report] || [regexp {Fatal:|errors=[1-9][0-9]*|ISSUE_ORDER|RETIRE_ORDER|_TAG|EARLY_} $report]} {error "Fixture failed; inspect $simlog"}
set results [file join $exp_dir results verification full_matrix]
file mkdir $results
set saved [file join $results L${layer}_${dataset}.log]
file copy -force $simlog $saved
puts "PASS layer=$layer dataset=$dataset log=$saved"
close_project
exit
