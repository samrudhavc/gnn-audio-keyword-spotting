set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir setup_pipelined_gui.tcl]
set result_dir [file join $script_dir results full_regression]
file mkdir $result_dir
set fixtures [list [list directed 32 5] [list random 4671 20] \
    [list sample_0 11273 1] [list sample_1 9386 1] [list sample_2 10424 1]]
foreach fixture $fixtures {
    lassign $fixture dataset event_count sample_count
    set capture [file join $result_dir "${dataset}_pipelined_rtl.mem"]
    tiny_pipeline_configure_fixture $dataset $event_count $sample_count $capture
    launch_simulation -mode behavioral
    restart
    run all
    close_sim
    set sim_log [file join $script_dir gui_project tiny_absolute_pipelined_integrated.sim sim_1 behav xsim simulate.log]
    set saved_log [file join $result_dir "${dataset}.simulate.log"]
    if {![file exists $sim_log]} {error "Missing simulation log for $dataset"}
    file copy -force $sim_log $saved_log
    set fh [open $saved_log r]
    set contents [read $fh]
    close $fh
    if {[string first {$finish called} $contents] < 0} {error "$dataset did not terminate normally"}
    if {[regexp -nocase {Fatal:|errors=[1-9][0-9]*} $contents]} {error "$dataset reported a simulation failure"}
    puts "PASS dataset=$dataset events=$event_count samples=$sample_count log=$saved_log capture=$capture"
}
puts "PIPELINED_FULL_REGRESSION all five fixtures completed sequentially"
exit
