set_param general.maxThreads 1
open_checkpoint [lindex $argv 1]
set rom [get_cells -hier -filter {NAME =~ mean_pipe/g0_b* && REF_NAME == LUT5}]
puts "LUT5 count [llength $rom]"
foreach {key pattern} {time *multiply_25x25_return/DSP_A_B_DATA_INST channel *s2_product_f_reg/DSP_A_B_DATA_INST high *s2_product_t_reg/DSP_A_B_DATA_INST} {
    set dst [get_cells -hier -filter "NAME =~ $pattern"]
    report_timing -through $rom -to $dst -max_paths 1 -input_pins -file lookup_$key.rpt
}
foreach key {t_feature_reg f_feature_reg out_edges_reg out_event_reg} {
    set regs [get_cells -hier -filter "NAME =~ $key* && REF_NAME =~ FD*"]
    set pins [get_pins -of_objects $regs -filter {REF_PIN_NAME == D}]
    report_timing -to $pins -max_paths 1 -input_pins -file data_$key.rpt
}
set f [open rom.tsv w]
foreach c $rom {
    set net [get_nets -of_objects [get_pins $c/O]]
    puts $f "$c\t[get_property INIT $c]\t[get_pins -of_objects $net -filter {DIRECTION == IN}]"
}
close $f
close_design
exit
