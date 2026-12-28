# Isolated Vivado GUI/XSim simulation for the context memory prototype.
set here [file dirname [file normalize [info script]]]
set project_dir [file join $here gui_project]
set project_name tiny_context_memory_experiment
set rtl_file [file join $here tiny_context_memory_bram.sv]
set tb_file [file join $here tb_tiny_context_memory_bram.sv]

create_project -force $project_name $project_dir -part xczu7ev-ffvc1156-2-e
set_property simulator_language Mixed [current_project]
add_files -fileset sim_1 -norecurse [list $rtl_file $tb_file]
set_property top tb_tiny_context_memory_bram [get_filesets sim_1]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]
update_compile_order -fileset sim_1
launch_simulation -mode behavioral
run all
close_sim
close_project
exit
