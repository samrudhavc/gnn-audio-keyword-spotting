set root [file normalize [file join [file dirname [file normalize [info script]]] .. .. .. .. ..]]
if {$argc < 2} {error "Usage: -tclargs <dataset> <event_count>"}
set dataset [lindex $argv 0]
set event_count [lindex $argv 1]
set base [file join $root HW verification tiny_absolute_graph $dataset]
set refs [file join $root HW verification tiny_absolute_layers $dataset]
set weight [file join $root HW mem_tiny conv_2_weights.mem]
foreach p [list $base $refs $weight] {if {![file exists $p]} {error "Missing required fixture or weight: $p"}}

set expdir [file normalize [file dirname [info script]]]
set projdir [file join $expdir gui_project $dataset]
file mkdir $projdir
create_project -force conv2_bram_equivalence $projdir -part xczu7ev-ffvc1156-2-e
set_property target_language SystemVerilog [current_project]
set_property simulator_language Mixed [current_project]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]

foreach src [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src convolution_tiny_int8.sv] \
    [file join $expdir conv2_context_memory_bram.sv] \
    [file join $expdir convolution_tiny_int8_bram.sv]] {
    add_files -fileset sources_1 -norecurse $src
}
set tb [file join $expdir tb_tiny_conv2_bram_equiv.sv]
add_files -fileset sim_1 -norecurse $tb
set_property top tb_tiny_conv2_bram_equiv [get_filesets sim_1]
set_property generic [list "WEIGHTS_PATH=\"$weight\""] [get_filesets sim_1]
set simopts "-testplusarg BASE=$base -testplusarg REFS=$refs -testplusarg N=$event_count"
set_property -name xsim.simulate.xsim.more_options -value $simopts -objects [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
launch_simulation -mode behavioral
run all
close_sim
close_project
exit
