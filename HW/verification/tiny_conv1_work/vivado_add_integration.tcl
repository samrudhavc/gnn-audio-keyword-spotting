# Run in Vivado Tcl console with the existing project open.
# Set root to the absolute repository root before sourcing this file.
if {![info exists root]} {error "Set root to the absolute repository root before sourcing"}
set root [file normalize $root]
foreach source {mnist_pkg.sv edges_gen_tiny.sv feature_gen_tiny.sv generate_graph_tiny.sv vector_multiplication_tiny.sv convolution_tiny_conv1.sv tiny_graph_conv1.sv} {
    set p [file join $root HW src $source]
    if {[llength [get_files -quiet $p]] == 0} {add_files -fileset sources_1 -norecurse $p}
}
set tb [file join $root HW tb tb_tiny_graph_conv1.sv]
if {[llength [get_files -quiet $tb]] == 0} {add_files -fileset sim_1 -norecurse $tb}
set_property top tb_tiny_graph_conv1 [get_filesets sim_1]
set weights [file join $root HW mem_tiny conv_1_weights.mem]
set_property generic "WEIGHTS_PATH=\"$weights\"" [get_filesets sim_1]
set data [file join $root HW verification tiny_conv1_work sample_0]
set_property -name xsim.simulate.xsim.more_options -value "-testplusarg DIR=$data -testplusarg N=11273" -objects [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
launch_simulation
