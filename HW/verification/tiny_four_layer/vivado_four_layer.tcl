# Source with the existing project open; set root, dataset and event_count first.
if {![info exists root]} {error "Set root to the absolute repository root"}
if {![info exists dataset]} {set dataset integrated_directed}
if {![info exists event_count]} {set event_count 32}
set root [file normalize $root]
foreach source {mnist_pkg.sv edges_gen_tiny.sv feature_gen_tiny.sv generate_graph_tiny.sv vector_multiplication_tiny.sv convolution_tiny_conv1.sv tiny_graph_conv1.sv convolution_tiny_int8.sv tiny_graph_conv2.sv tiny_graph_conv3.sv tiny_graph_conv4.sv} {
    set p [file join $root HW src $source]
    if {[llength [get_files -quiet $p]] == 0} {add_files -fileset sources_1 -norecurse $p}
}
set tb [file join $root HW tb tb_tiny_graph_conv4.sv]
if {[llength [get_files -quiet $tb]] == 0} {add_files -fileset sim_1 -norecurse $tb}
set_property top tb_tiny_graph_conv4 [get_filesets sim_1]
set generics {}
for {set i 1} {$i<=4} {incr i} {
    lappend generics "W$i=\"[file join $root HW mem_tiny conv_${i}_weights.mem]\""
}
set_property generic $generics [get_filesets sim_1]
set base [file join $root HW verification tiny_conv1_work $dataset]
set refs [file join $root HW verification tiny_four_layer $dataset]
set_property -name xsim.simulate.xsim.more_options -value "-testplusarg BASE=$base -testplusarg REFS=$refs -testplusarg N=$event_count" -objects [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
launch_simulation
