set root [file normalize [file join [file dirname [info script]] ../../..]]
set out [file join $root HW verification tiny_conv1_work synthesis]
file mkdir $out
set_param general.maxThreads 1
foreach source {mnist_pkg.sv edges_gen_tiny.sv feature_gen_tiny.sv generate_graph_tiny.sv vector_multiplication_tiny.sv convolution_tiny_conv1.sv tiny_graph_conv1.sv} {
    read_verilog -sv [file join $root HW src $source]
}
cd [file join $root HW mem_tiny]
synth_design -top tiny_graph_conv1 -part xczu7ev-ffvc1156-2-e -mode out_of_context
create_clock -name clk -period 10.000 [get_ports clk]
report_utilization -file [file join $out utilization.rpt]
report_timing_summary -file [file join $out timing_summary.rpt]
report_drc -file [file join $out drc.rpt]
write_checkpoint -force [file join $out tiny_graph_conv1_ooc.dcp]
