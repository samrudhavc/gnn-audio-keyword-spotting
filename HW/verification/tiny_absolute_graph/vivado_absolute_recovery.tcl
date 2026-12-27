# Source in an open copy of Tiny_Graph_Verification.
# Optional variables before sourcing: test_mode (dataset, flow_reset, or edges),
# dataset, event_count, sample_count, launch (1 by default). dataset may be
# directed, random, or sample_0..2.
set root [file normalize [file join [file dirname [file normalize [info script]]] .. .. ..]]
if {![info exists dataset]} {set dataset directed}
if {![info exists launch]} {set launch 1}
if {![info exists test_mode]} {set test_mode dataset}
if {![info exists _tiny_absolute_previous_dataset] ||
    $_tiny_absolute_previous_dataset ne $dataset} {
    unset -nocomplain event_count sample_count
    set _tiny_absolute_previous_dataset $dataset
}
if {![info exists event_count] || ![info exists sample_count]} {
    switch -- $dataset {
        directed {set event_count 32; set sample_count 5}
        random {set event_count 4671; set sample_count 20}
        sample_0 {set event_count 11273; set sample_count 1}
        sample_1 {set event_count 9386; set sample_count 1}
        sample_2 {set event_count 10424; set sample_count 1}
        default {error "Unknown dataset '$dataset'"}
    }
}

foreach source {convolution_tiny_int8.sv feature_gen_tiny_absolute.sv generate_graph_tiny_absolute.sv \
                tiny_graph_conv1_absolute.sv tiny_graph_conv2_absolute.sv \
                tiny_graph_conv3_absolute.sv tiny_graph_conv4_absolute.sv \
                tiny_mean_pool.sv tiny_graph_pool_absolute.sv} {
    set p [file join $root HW src $source]
    if {[llength [get_files -quiet $p]] == 0} {
        add_files -fileset sources_1 -norecurse $p
    }
}
foreach tb_name {tb_tiny_graph_pool_absolute.sv tb_tiny_graph_pool_absolute_flow_reset.sv \
                 tb_generate_graph_tiny_absolute_edges.sv} {
    set tb [file join $root HW tb $tb_name]
    if {[llength [get_files -quiet $tb]] == 0} {add_files -fileset sim_1 -norecurse $tb}
}
if {$test_mode eq "dataset"} {
    set sim_top tb_tiny_graph_pool_absolute
} elseif {$test_mode eq "flow_reset"} {
    set sim_top tb_tiny_graph_pool_absolute_flow_reset
    # This bench deliberately sends just one event; use the one-event
    # directed_03 fixture so its pooled reference is the same transaction.
    set dataset directed_03
} elseif {$test_mode eq "edges"} {
    set sim_top tb_generate_graph_tiny_absolute_edges
} else {
    error "Unknown test_mode '$test_mode' (expected dataset, flow_reset, or edges)"
}
set_property top $sim_top [get_filesets sim_1]
if {$test_mode eq "edges"} {
    set_property generic {} [get_filesets sim_1]
} else {
    set generics {}
    for {set i 1} {$i <= 4} {incr i} {
        lappend generics "W$i=\"[file join $root HW mem_tiny conv_${i}_weights.mem]\""
    }
    set_property generic $generics [get_filesets sim_1]
}
set base [file join $root HW verification tiny_absolute_graph $dataset]
set refs [file join $root HW verification tiny_absolute_layers $dataset]
set pool [file join $root HW verification tiny_absolute_pool $dataset]
if {$test_mode eq "edges"} {
    set options "-testplusarg BASE=$base -testplusarg N=$event_count -testplusarg S=$sample_count"
} else {
    set options "-testplusarg BASE=$base -testplusarg REFS=$refs -testplusarg POOL=$pool"
}
if {$test_mode eq "dataset"} {
    append options " -testplusarg N=$event_count -testplusarg S=$sample_count"
}
if {[info exists rtl_out] && $rtl_out ne ""} {
    append options " -testplusarg OUT=$rtl_out"
}
set_property -name xsim.simulate.xsim.more_options -value $options -objects [get_filesets sim_1]
set_property xsim.elaborate.xelab.more_options {} [get_filesets sim_1]
set_property xsim.elaborate.mt_level off [get_filesets sim_1]

# The baseline project carries graph-generator waveform files whose top-level
# signal names do not exist in this absolute graph-to-pool testbench. Remove
# their project references, preserving the files themselves, and select the
# dedicated absolute waveform configuration instead.
foreach legacy_name {Tiny_Edge_Generator_Verified.wcfg tb_generate_graph_tiny_shd_behav.wcfg} {
    set legacy_wcfg [file join $root VIVADO Tiny_Graph_Verification $legacy_name]
    set legacy_file [get_files -quiet $legacy_wcfg]
    if {[llength $legacy_file]} {remove_files -fileset sim_1 $legacy_file}
}
if {$test_mode eq "dataset"} {
    set absolute_wcfg [file join $root VIVADO Tiny_Absolute_Verification Tiny_Absolute_Graph_Pool.wcfg]
} elseif {$test_mode eq "flow_reset"} {
    set absolute_wcfg [file join $root VIVADO Tiny_Absolute_Verification Tiny_Absolute_Flow_Reset.wcfg]
} else {
    # Existing pool waveforms have a different top. Do not load them for the
    # edge scoreboard; a fresh GUI wave can be saved under its own top name.
    foreach wave_name {Tiny_Absolute_Graph_Pool.wcfg Tiny_Absolute_Layer_Debug.wcfg Tiny_Absolute_Flow_Reset.wcfg} {
        set wave_file [get_files -quiet [file join $root VIVADO Tiny_Absolute_Verification $wave_name]]
        if {[llength $wave_file]} {remove_files -fileset sim_1 $wave_file}
    }
    set absolute_wcfg [file join $root VIVADO Tiny_Absolute_Verification Tiny_Absolute_Edge_Scoreboard.wcfg]
}
if {[file exists $absolute_wcfg] && ![llength [get_files -quiet $absolute_wcfg]]} {
    add_files -fileset sim_1 -norecurse $absolute_wcfg
}
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
if {$launch} {launch_simulation}
