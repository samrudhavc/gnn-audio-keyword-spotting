# Run in the isolated project created by setup_gui_project.tcl. The script
# serializes all 3 memory widths and 15 layer/dataset pairs in one GUI process.
set expdir [file normalize [file dirname [info script]]]
set root [file normalize [file join $expdir .. .. .. .. ..]]
set base_root [file join $root HW verification tiny_absolute_graph]
set ref_root [file join $root HW verification tiny_absolute_layers]
set n_by_dataset [dict create directed 32 random 4671 sample_0 11273 sample_1 9386 sample_2 10424]
set weight_by_layer [dict create 2 [file join $root HW mem_tiny conv_2_weights.mem] \
                               3 [file join $root HW mem_tiny conv_3_weights.mem] \
                               4 [file join $root HW mem_tiny conv_4_weights.mem]]

foreach width {64 128 256} {
    set_property top tb_context_memory_bram_param [get_filesets sim_1]
    set_property generic [list "DATA_WIDTH=$width"] [get_filesets sim_1]
    set_property -name xsim.simulate.xsim.more_options -value {} -objects [get_filesets sim_1]
    update_compile_order -fileset sim_1
    launch_simulation -mode behavioral
    run all
    close_sim
}

foreach layer {2 3 4} {
    foreach dataset {directed random sample_0 sample_1 sample_2} {
        set n [dict get $n_by_dataset $dataset]
        set base [file join $base_root $dataset]
        set refs [file join $ref_root $dataset]
        set weight [dict get $weight_by_layer $layer]
        set_property top tb_int8_bram_generalized_equiv [get_filesets sim_1]
        set_property generic [list "LAYER=$layer" "WEIGHTS_PATH=\"$weight\""] [get_filesets sim_1]
        set opts "-testplusarg BASE=$base -testplusarg REFS=$refs -testplusarg N=$n"
        set_property -name xsim.simulate.xsim.more_options -value $opts -objects [get_filesets sim_1]
        update_compile_order -fileset sim_1
        puts "START generalized INT8 Conv$layer dataset=$dataset N=$n"
        launch_simulation -mode behavioral
        run all
        close_sim
    }
}
set_property top tb_int8_bram_generalized_handshake [get_filesets sim_1]
set handshake_weight [file join $root HW mem_tiny conv_2_weights.mem]
set_property generic [list "WEIGHTS_PATH=\"$handshake_weight\""] [get_filesets sim_1]
set_property -name xsim.simulate.xsim.more_options -value {} -objects [get_filesets sim_1]
update_compile_order -fileset sim_1
puts "START generalized INT8 handshake/reset regression"
launch_simulation -mode behavioral
run all
close_sim
puts "GENERALIZED INT8 GUI MATRIX COMPLETE"
