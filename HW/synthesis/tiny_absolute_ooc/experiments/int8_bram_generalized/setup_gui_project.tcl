# Source in a fresh Vivado 2025.2 GUI Tcl Console. This project is isolated
# from the golden Tiny verification projects and all existing Conv2 artifacts.
set expdir [file normalize [file dirname [info script]]]
set root [file normalize [file join $expdir .. .. .. .. ..]]
set project_dir [file join $expdir gui_project]
create_project -force tiny_int8_bram_generalized $project_dir -part xczu7ev-ffvc1156-2-e
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]
foreach src [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src convolution_tiny_int8.sv] \
    [file join $expdir tiny_context_memory_bram_param.sv] \
    [file join $expdir convolution_tiny_int8_bram_generalized.sv]] {
    add_files -fileset sources_1 -norecurse $src
}
foreach tb [list [file join $expdir tb_context_memory_bram_param.sv] \
                 [file join $expdir tb_int8_bram_generalized_equiv.sv] \
                 [file join $expdir tb_int8_bram_generalized_handshake.sv]] {
    add_files -fileset sim_1 -norecurse $tb
}
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Created isolated project at $project_dir"
puts "Run source $expdir/run_gui_matrix.tcl from this project's Tcl Console."
