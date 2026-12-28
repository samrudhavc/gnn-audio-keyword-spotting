# Source this from the Vivado Tcl Console after setting `dataset` and
# `event_count`. This script only configures the isolated experimental project;
# it does not launch simulation or exit Vivado.
if {![info exists dataset] || ![info exists event_count]} {
    error "Set dataset and event_count first (for example: set dataset directed; set event_count 32)"
}
set allowed_counts [dict create directed 32 random 4671 sample_0 11273 sample_1 9386 sample_2 10424]
if {![dict exists $allowed_counts $dataset]} {error "Unsupported dataset '$dataset'"}
if {$event_count != [dict get $allowed_counts $dataset]} {
    error "event_count for $dataset must be [dict get $allowed_counts $dataset]"
}

set _this_script [file normalize [info script]]
set _expdir [file dirname $_this_script]
set _root [file normalize [file join $_expdir .. .. .. .. ..]]
set ::tiny_conv2_bram_root $_root
set _base [file join $_root HW verification tiny_absolute_graph $dataset]
set _refs [file join $_root HW verification tiny_absolute_layers $dataset]
set _weights [file join $_root HW mem_tiny conv_2_weights.mem]
foreach _p [list $_base $_refs $_weights] {
    if {![file exists $_p]} {error "Required experiment input does not exist: $_p"}
}

# Each dataset gets an isolated project directory. Refuse to repurpose or
# alter any other open project (especially Tiny_Graph_Verification).
set _projdir [file join $_expdir gui_project manual_$dataset]
set _xpr [file join $_projdir conv2_bram_manual.xpr]
set _active [current_project -quiet]
if {[llength $_active]} {
    set _active_dir [file normalize [get_property DIRECTORY $_active]]
    if {$_active_dir ne [file normalize $_projdir]} {
        error "A different Vivado project is open. Close it without saving, then source this setup to create the isolated Conv2 experiment project."
    }
} elseif {[file exists $_xpr]} {
    open_project $_xpr
} else {
    file mkdir $_projdir
    create_project conv2_bram_manual $_projdir -part xczu7ev-ffvc1156-2-e
}

set_property target_language SystemVerilog [current_project]
set_property simulator_language Mixed [current_project]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]

foreach _src [list \
    [file join $_root HW src mnist_pkg.sv] \
    [file join $_root HW src convolution_tiny_int8.sv] \
    [file join $_expdir conv2_context_memory_bram.sv] \
    [file join $_expdir convolution_tiny_int8_bram.sv]] {
    if {![llength [get_files -quiet $_src]]} {add_files -fileset sources_1 -norecurse $_src}
}
set _tb [file join $_expdir tb_tiny_conv2_bram_equiv.sv]
if {![llength [get_files -quiet $_tb]]} {add_files -fileset sim_1 -norecurse $_tb}
set_property top tb_tiny_conv2_bram_equiv [get_filesets sim_1]
set_property generic [list "WEIGHTS_PATH=\"$_weights\""] [get_filesets sim_1]

proc tiny_conv2_bram_set_dataset {name count} {
    set counts [dict create directed 32 random 4671 sample_0 11273 sample_1 9386 sample_2 10424]
    if {![dict exists $counts $name] || $count != [dict get $counts $name]} {
        error "Expected one of: directed 32, random 4671, sample_0 11273, sample_1 9386, sample_2 10424"
    }
    set root $::tiny_conv2_bram_root
    set base [file join $root HW verification tiny_absolute_graph $name]
    set refs [file join $root HW verification tiny_absolute_layers $name]
    set opts "-testplusarg BASE=$base -testplusarg REFS=$refs -testplusarg N=$count"
    set_property -name xsim.simulate.xsim.more_options -value $opts -objects [get_filesets sim_1]
    puts "Conv2 BRAM equivalence configured: $name, $count events. Run launch_simulation -mode behavioral, then run all."
}

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
tiny_conv2_bram_set_dataset $dataset $event_count
puts "Isolated project: [get_property DIRECTORY [current_project]]"
puts "Golden weight memory: $_weights"
puts "Elaboration threading: [get_property xsim.elaborate.mt_level [get_filesets sim_1]]"
puts "Setup complete; simulation has not been launched."
