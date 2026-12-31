set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir setup_pipelined_gui.tcl]
set result_dir [file join $script_dir results full_regression]
file mkdir $result_dir
foreach fixture {{sample_0 11273 1} {sample_1 9386 1} {sample_2 10424 1}} {
    lassign $fixture dataset event_count sample_count
    set capture [file join $result_dir "${dataset}_pipelined_rtl.mem"]
    tiny_pipeline_configure_fixture $dataset $event_count $sample_count $capture
    launch_simulation -mode behavioral
    restart
    run all
    close_sim
    set sim_log [file join $script_dir gui_project tiny_absolute_pipelined_integrated.sim sim_1 behav xsim simulate.log]
    set saved_log [file join $result_dir "${dataset}_capture.simulate.log"]
    file copy -force $sim_log $saved_log
    set f [open $saved_log r]; set contents [read $f]; close $f
    if {[string first {$finish called} $contents] < 0 || [regexp -nocase {Fatal:|errors=[1-9][0-9]*} $contents]} {error "$dataset capture run failed"}
    if {![file exists $capture]} {error "Missing pooled capture $capture"}
    puts "PASS captured $dataset to $capture"
}
exit
