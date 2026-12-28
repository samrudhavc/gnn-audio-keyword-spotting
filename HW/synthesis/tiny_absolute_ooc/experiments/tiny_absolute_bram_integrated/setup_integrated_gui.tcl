# Open or create only the isolated experimental project for the live BRAM cascade.
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir ../../../../..]]
set project_dir [file join $script_dir gui_project]
file mkdir $project_dir

set xpr [file join $project_dir tiny_absolute_bram_integrated.xpr]
if {[file exists $xpr]} {
    open_project $xpr
} else {
    create_project tiny_absolute_bram_integrated $project_dir -part xczu7ev-ffvc1156-2-e
}

set rtl_files [list \
    [file join $root HW src mnist_pkg.sv] \
    [file join $root HW src edges_gen_tiny.sv] \
    [file join $root HW src feature_gen_tiny_absolute.sv] \
    [file join $root HW src generate_graph_tiny_absolute.sv] \
    [file join $root HW src vector_multiplication_tiny.sv] \
    [file join $root HW src convolution_tiny_conv1.sv] \
    [file join $root HW src tiny_graph_conv1_absolute.sv] \
    [file join $root HW src convolution_tiny_int8.sv] \
    [file join $root HW src tiny_graph_conv2_absolute.sv] \
    [file join $root HW src tiny_graph_conv3_absolute.sv] \
    [file join $root HW src tiny_graph_conv4_absolute.sv] \
    [file join $root HW src tiny_mean_pool.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized tiny_context_memory_bram_param.sv] \
    [file join $root HW synthesis tiny_absolute_ooc experiments int8_bram_generalized convolution_tiny_int8_bram_generalized.sv] \
    [file join $script_dir tiny_graph_pool_absolute_bram.sv]]
set tb_files [list \
    [file join $script_dir tb_tiny_graph_pool_absolute_bram.sv] \
    [file join $script_dir tb_tiny_graph_pool_absolute_bram_flow_reset.sv]]

foreach f $rtl_files {
    if {![file exists $f]} {error "Missing RTL dependency: $f"}
    if {[llength [get_files -quiet $f]] == 0} {add_files -fileset sources_1 -norecurse $f}
}
foreach f $tb_files {
    if {![file exists $f]} {error "Missing testbench: $f"}
    if {[llength [get_files -quiet $f]] == 0} {add_files -fileset sim_1 -norecurse $f}
}

set_property xsim.elaborate.mt_level off [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

proc tiny_bram_configure {mode} {
    global root
    set simfs [get_filesets sim_1]
    set generic_values [list \
        "W1=[file normalize [file join $root HW mem_tiny conv_1_weights.mem]]" \
        "W2=[file normalize [file join $root HW mem_tiny conv_2_weights.mem]]" \
        "W3=[file normalize [file join $root HW mem_tiny conv_3_weights.mem]]" \
        "W4=[file normalize [file join $root HW mem_tiny conv_4_weights.mem]]"]
    set_property generic $generic_values $simfs
    set_property xsim.elaborate.mt_level off $simfs
    set_property xsim.elaborate.xelab.more_options {} $simfs
    if {$mode eq "directed"} {
        set_property top tb_tiny_graph_pool_absolute_bram $simfs
        set base [file normalize [file join $root HW verification tiny_absolute_graph directed]]
        set refs [file normalize [file join $root HW verification tiny_absolute_layers directed]]
        set pool [file normalize [file join $root HW verification tiny_absolute_pool directed]]
        set options [list -testplusarg "BASE=$base" -testplusarg "REFS=$refs" -testplusarg "POOL=$pool" -testplusarg N=32 -testplusarg S=5]
    } elseif {$mode eq "flow_reset"} {
        set_property top tb_tiny_graph_pool_absolute_bram_flow_reset $simfs
        set options {}
    } else {
        error "Unknown Tiny BRAM integration mode '$mode'"
    }
    set_property -name xsim.simulate.xsim.more_options -value [join $options " "] -objects $simfs
    update_compile_order -fileset sim_1
    puts "Configured Tiny BRAM integration mode=$mode top=[get_property top $simfs]"
}

proc tiny_bram_configure_fixture {dataset event_count sample_count output_file} {
    global root
    set simfs [get_filesets sim_1]
    set_property top tb_tiny_graph_pool_absolute_bram $simfs
    set base [file normalize [file join $root HW verification tiny_absolute_graph $dataset]]
    set refs [file normalize [file join $root HW verification tiny_absolute_layers $dataset]]
    set pool [file normalize [file join $root HW verification tiny_absolute_pool $dataset]]
    foreach d [list $base $refs $pool] {if {![file isdirectory $d]} {error "Missing fixture directory $d"}}
    set options [list -testplusarg "DATASET=$dataset" -testplusarg "BASE=$base" -testplusarg "REFS=$refs" \
        -testplusarg "POOL=$pool" -testplusarg "N=$event_count" \
        -testplusarg "S=$sample_count"]
    if {$output_file ne ""} {lappend options -testplusarg "OUT=[file normalize $output_file]"}
    set_property -name xsim.simulate.xsim.more_options -value [join $options " "] -objects $simfs
    set_property xsim.elaborate.mt_level off $simfs
    set_property xsim.elaborate.xelab.more_options {} $simfs
    update_compile_order -fileset sim_1
    puts "Configured dataset=$dataset events=$event_count samples=$sample_count"
}

tiny_bram_configure directed
puts "Isolated project ready: $xpr"
puts "Run manually with: launch_simulation -mode behavioral; run all; close_sim"
