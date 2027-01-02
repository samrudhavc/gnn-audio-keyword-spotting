set_param general.maxThreads 1
open_checkpoint [lindex $argv 1]
file mkdir paths
set summary [open status.tsv w]
puts $summary "scope\tstatus\tquery"
# Query one complete setup path per group. Never silently drop an empty selector.
proc group {pattern {kind any}} {
    set filter "NAME =~ $pattern"
    if {$kind ne "any"} {append filter " && REF_NAME =~ $kind"}
    return [get_cells -quiet -hierarchical -filter $filter]
}
proc query {label args} {
    global summary
    set opts {}
    set description {}
    foreach {option template} $args {
        set cells [group $template]
        if {$option in {data enable resetpin}} {
            set pin [expr {$option eq "data" ? "D" : ($option eq "enable" ? "CE" : "R")}]
            set cells [group $template FD*]
            if {[llength $cells]} {
                set cells [get_pins -quiet -of_objects $cells -filter "REF_PIN_NAME == $pin"]
            }
            set option to
            append template /$pin
        } elseif {$option eq "launch"} {
            set cells [group $template FD*]
            set option from
        }
        lappend description "$option=${template}([llength $cells])"
        if {![llength $cells]} {
            puts $summary "$label\tEMPTY\t$description"
            return
        }
        lappend opts -$option $cells
    }
    set file paths/$label.rpt
    if {[catch {report_timing -delay_type max {*}$opts -max_paths 1 -input_pins -path_type full_clock_expanded -file $file} msg]} {
        puts $summary "$label\tFAILED\t$description $msg"
    } else {
        set fd [open $file]
        set valid [regexp {Slack \((MET|VIOLATED)\)} [read $fd]]
        close $fd
        puts $summary "$label\t[expr {$valid ? {TIMED} : {NO_FINITE_PATH}}]\t$description"
    }
    flush $summary
}
set g conv1_stage/graph
set f $g/u_feature_gen
set m $f/mean_pipe
set q $f/normalize_pipe
set c conv1_stage/conv1
query edges through $g/u_edges_gen/*
query graph_control data $g/transaction_active_reg*
query feature_all through $f/*
foreach axis {t f} {
    query accumulate_$axis data $f/sum_${axis}_reg*
    query half_up_$axis launch $f/num_edges_reg* data $m/s1_x_${axis}_reg*
    query lookup_$axis through conv1_stage/g0_b* to $m/s2_product_${axis}_reg/DSP_A_B_DATA_INST
    query reciprocal_$axis to $m/s2_product_${axis}_reg/DSP_OUTPUT_INST
    query correction_$axis through $m/q_${axis}_corrected3/DSP_MULTIPLIER_INST data $m/out_mean_${axis}_reg*
    query mean_boundary_$axis to $q/s1_recip_product_${axis}_reg/DSP_A_B_DATA_INST
    query normalization_$axis to $q/s1_recip_product_${axis}_reg/DSP_OUTPUT_INST
    query q16_residual_$axis to $q/floor_q_${axis}2/DSP_OUTPUT_INST
    query nearest_even_$axis data $q/out_feature_${axis}_reg*
    query retirement_$axis data $f/${axis}_feature_reg*
}
query conv1_core through $c/*
query mac_data data $c/macs*.mac/output_matrix_reg*
query mac_enable enable $c/macs*.mac/output_matrix_reg*
query max_aggregation data $c/maxima_reg*
query conv1_context through $c/context_*
query conv1_context_read through $c/context_time* data $c/macs*.mac/output_matrix_reg*
query position_time launch $c/edges_reg_reg*dt* data $c/macs*.mac/output_matrix_reg*
query slot_to_mac launch $c/slot_reg* data $c/macs*.mac/output_matrix_reg*
foreach i {2 3 4} {
    query conv$i through conv${i}_stage/*
    query conv${i}_position data conv${i}_stage/position_*_reg*
    query conv${i}_context through conv${i}_stage/context_mem/*
}
query pool through pool_stage/*
query pool_divider through pool_stage/divider/*
query pool_retire data pool_stage/out_features_reg*
query pool_enable enable pool_stage/out_features_reg*
query integrated_control data outstanding_reg*
query input_gate enable $g/u_edges_gen/event_reg_reg*
query edge_to_feature launch $g/u_edges_gen/out_event_reg* data $f/event_reg_reg*
query feature_to_conv1 launch $f/*_feature_reg* data $c/time_reg*
foreach {a b name} {
    conv1_stage/conv1 conv2_stage c1_c2
    conv2_stage conv3_stage c2_c3
    conv3_stage conv4_stage c3_c4
    conv4_stage pool_stage c4_pool
} {
    query ${name}_all launch $a/out_*reg* to $b/*
    query ${name}_data launch $a/out_features_reg* data $b/*
    query ${name}_valid launch $a/out_event_reg*valid* to $b/*
}
query mac_reset resetpin $c/macs*.mac/output_matrix_reg*
query channel_position launch $c/slot_reg* through $c/macs*.mac/quotient5/DSP_MULTIPLIER_INST data $c/macs*.mac/output_matrix_reg*
query timestamp_position launch $c/edges_reg_reg*dt* through $c/macs*.mac/quotient6/DSP_MULTIPLIER_INST data $c/macs*.mac/output_matrix_reg*
query context_time_ram through $c/context_time_reg*/RAM* data $c/macs*.mac/output_matrix_reg*
query context_freq_ram through $c/context_freq_reg*/RAM* data $c/macs*.mac/output_matrix_reg*
query pool_bit_stages launch pool_stage/divider/*remainder_pipe_reg* data pool_stage/divider/g_quotient_bit*remainder_pipe_reg*
for {set i 1} {$i <= 8} {incr i} {
    query pool_bit_$i data pool_stage/divider/g_quotient_bit?$i?.remainder_pipe_reg*
}
query feature_valid launch $f/out_event_reg*valid* to $c/*
query ready_fan_in launch *outstanding_reg* enable $g/u_edges_gen/event_reg_reg*
set fd [open rom.tsv w]
foreach lut [group conv1_stage/g0_b* LUT5] {
    set nets [get_nets -segments -of_objects [get_pins $lut/O]]
    puts $fd "$lut\t[get_property INIT $lut]\t[get_pins -of_objects $nets -filter {DIRECTION == IN}]"
}
close $fd
close $summary
puts "SCOPES_COMPLETE"
close_design
exit
